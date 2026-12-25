"""Validate the expected, complete release distribution set without executing it."""

import email.parser
import pathlib
import re
import sys
import tarfile
import zipfile


PYTHONS = {"cp39", "cp310", "cp311", "cp312", "cp313", "cp314"}
PLATFORMS = {"linux-x64", "linux-arm64", "windows-x64", "macos-x64", "macos-arm64"}
EXPECTED = {(py, platform) for py in PYTHONS for platform in PLATFORMS}


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def metadata_ok(data, version):
    meta = email.parser.BytesParser().parsebytes(data)
    require(meta["Name"].replace("_", "-") == "xieqi-python", "Unexpected package name")
    require(meta["Version"] == version, "Unexpected package version")
    require(meta["License-Expression"] == "BSD-3-Clause", "Unexpected package license")
    return meta


def safe_name(name):
    path = pathlib.PurePosixPath(name)
    return not path.is_absolute() and ".." not in path.parts and "\\" not in name


def platform_for(tag):
    if tag == "win_amd64":
        return "windows-x64"
    if re.fullmatch(r"macosx_\d+_\d+_x86_64", tag):
        return "macos-x64"
    if re.fullmatch(r"macosx_\d+_\d+_arm64", tag):
        return "macos-arm64"
    # The release workflow promises manylinux_2_28 wheels. Wheel filenames may
    # contain multiple compatible platform tags separated by dots.
    tags = tag.split(".")
    for suffix, platform in [("x86_64", "linux-x64"), ("aarch64", "linux-arm64")]:
        if f"manylinux_2_28_{suffix}" in tags and all(t.endswith("_" + suffix) for t in tags):
            return platform
    raise ValueError(f"Unexpected wheel platform: {tag}")


def validate(directory, version):
    actual = set()
    license_dir = pathlib.Path(__file__).resolve().parents[2] / "crates/xieqi-python"
    expected_licenses = {
        p.relative_to(license_dir).as_posix(): p.read_bytes()
        for p in (license_dir / "third_party_licenses").rglob("*") if p.is_file()
    }
    expected_licenses["LICENSE"] = (license_dir / "LICENSE").read_bytes()
    archives = sorted(directory.iterdir())
    require(len(archives) == 31, f"Expected 31 distribution files, got {len(archives)}")
    prefix = f"xieqi_python-{version}"
    source = directory / f"{prefix}.tar.gz"
    require(source.is_file(), "Missing source archive")
    with tarfile.open(source, "r:gz") as archive:
        members = archive.getmembers()
        require(all(safe_name(m.name) and (m.isfile() or m.isdir()) for m in members), "Unsafe source member")
        metadata = archive.extractfile(f"{prefix}/PKG-INFO")
        meta = metadata_ok(metadata.read(), version)
        require(set(meta.get_all("License-File", [])) == set(expected_licenses), "Source license list mismatch")
        for name, contents in expected_licenses.items():
            require(safe_name(name) and archive.getmember(f"{prefix}/{name}").isfile(), "Missing source license file")
            require(archive.extractfile(f"{prefix}/{name}").read() == contents, "Source license contents changed")
    for path in archives:
        if path == source:
            continue
        require(path.is_file() and path.name.startswith(prefix + "-") and path.suffix == ".whl", "Unexpected distribution file")
        components = path.stem[len(prefix) + 1:].split("-")
        require(len(components) == 3, "Unexpected wheel filename")
        py, abi, platform_tag = components
        require(py in PYTHONS and abi == py, "Unexpected wheel interpreter or ABI")
        pair = (py, platform_for(platform_tag))
        require(pair not in actual, "Duplicate interpreter/platform wheel")
        with zipfile.ZipFile(path) as wheel:
            names = wheel.namelist()
            require(len(set(names)) == len(names) and all(safe_name(n) for n in names), "Unsafe wheel member")
            dist = f"{prefix}.dist-info"
            meta = metadata_ok(wheel.read(f"{dist}/METADATA"), version)
            info = email.parser.BytesParser().parsebytes(wheel.read(f"{dist}/WHEEL"))
            require(info.get("Root-Is-Purelib", "").lower() == "false", "Unexpected pure-Python wheel")
            tags = set(info.get_all("Tag", []))
            require(tags and all(f"{py}-{abi}-{tag}" in tags for tag in platform_tag.split(".")), "Wheel metadata tag mismatch")
            require(set(meta.get_all("License-File", [])) == set(expected_licenses), "Wheel license list mismatch")
            for name, contents in expected_licenses.items():
                require(safe_name(name) and f"{dist}/licenses/{name}" in names, "Missing wheel license file")
                require(wheel.read(f"{dist}/licenses/{name}") == contents, "Wheel license contents changed")
        actual.add(pair)
    require(actual == EXPECTED, f"Incomplete wheel set: {EXPECTED - actual}")
    print("Validated 30 interpreter/platform wheels and one source archive")


if __name__ == "__main__":
    validate(pathlib.Path(sys.argv[1]), sys.argv[2])
