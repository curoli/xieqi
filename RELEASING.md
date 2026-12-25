# Releasing Xieqi

This repository publishes:

- `xieqi-core` to `crates.io`
- `xieqi-engine` to `crates.io`
- `xieqi-render` to `crates.io`
- `xieqi-python` to PyPI

`xieqi-cli`, `xieqi-mobile`, and the Rust crate `xieqi-python` are marked
`publish = false` on `crates.io`. Previous Sanqi releases remain unchanged.

## One-time setup

Configure GitHub before the first release:

- add the repository secret `CARGO_REGISTRY_TOKEN`
- create the GitHub Actions environment `crates-io`, restricted to branch `main`
- create the GitHub Actions environment `pypi`, restricted to branch `main`
- configure PyPI Trusted Publishing for the `pypi` environment

For the PyPI Trusted Publisher, use values that match the workflow claims:

- PyPI project: `xieqi-python`
- owner: `curoli`
- repository: `xieqi`
- workflow filename: `release-python.yml`
- environment: `pypi`

## Before cutting a release

1. Update the workspace version, internal dependency versions, and Python project
   version consistently, then regenerate `Cargo.lock`.
2. Move the pending changes in `CHANGELOG.md` into the release entry with its date.
3. Run the Rust publish dry run and build and test the Python distributions locally.
4. Verify the package-local licenses match the repository BSD-3-Clause LICENSE
   and update the Python third-party notices when dependencies or Rust change.
5. Commit and push the release changes, then wait for CI and the dependency security
   workflow to pass on that commit, including the Python wheel platform matrix.
6. Confirm that the release workflows still match the package names and versions.

Both release workflows must pass the RustSec dependency audit before publishing.

## Python distributions

The reusable `python-wheels.yml` workflow builds release wheels for CPython
3.9 through 3.14 on:

- Linux x86-64 and ARM64, using manylinux 2.28 (glibc 2.28 or newer)
- Windows x86-64
- macOS Intel and Apple Silicon

Each wheel is installed and the Python binding tests run on its native runner
before it is uploaded. CI exercises the same workflow on Python 3.9, 3.13, and
3.14. The release workflow builds a separate source distribution and merges it
with the tested wheels for PyPI Trusted Publishing. Publication requires every
wheel build, its tests, the source distribution, and the security audit to pass.

## Rust crate publish order

The release workflow publishes Rust crates in this order:

1. `xieqi-core`
2. `xieqi-engine`
3. `xieqi-render`

This order matters because `xieqi-engine` and `xieqi-render` depend on
`xieqi-core`.

## Cutting a release

Both workflows are dispatched manually; pushing a tag or merging a PR does not
publish packages. First run each workflow with `publish=false`, supplying the
exact intended version and the full tested Git commit SHA. On main, repeat the
verified runs with `publish=true` only when the exact commit is approved for
publication. Both workflows require that publication targets the current main
commit; the Publish jobs also require their protected environments. The Python
workflow builds all 30 platform/interpreter combinations and the source
archive before Trusted Publishing, without exposing publishing credentials to
build/test steps.

For Rust, Cargo 1.100 supports packaging and publishing all three crates
with one command and respects the dependency order. A maintainer can instead
publish explicitly using existing local Cargo authorization after a clean dry
run on the approved main commit:

```bash
cargo publish --locked --dry-run -p xieqi-core -p xieqi-engine -p xieqi-render
cargo publish --locked -p xieqi-core -p xieqi-engine -p xieqi-render
```

If publication is interrupted, verify which versions already exist on the
registry before retrying only the missing crates. Never overwrite or yank
older Sanqi packages as part of this release.

## After release

1. Verify the crates on `crates.io`.
2. Verify the wheel and sdist on PyPI, including provenance and checksums.
3. Create an annotated tag and GitHub release notes for that verified commit.
