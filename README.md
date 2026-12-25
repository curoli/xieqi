# <img src="mobile/flutter_app/assets/branding/xieqi-logo.svg" alt="Xieqi logo" width="40" height="40"> Xieqi

Xieqi (协棋, Xiéqí) board game engine.

Here are the rules of Xieqi in
[English 🇬🇧](docs/rules/xieqi-en.md),
[German 🇩🇪](docs/rules/xieqi-de.md),
[Indonesian 🇮🇩](docs/rules/xieqi-id.md),
[Arabic 🇸🇦](docs/rules/xieqi-ar.md),
[Chinese 🇨🇳](docs/rules/xieqi-zh.md),
[Spanish 🇪🇸](docs/rules/xieqi-es.md),
[Turkish 🇹🇷](docs/rules/xieqi-tr.md),
[Hindi 🇮🇳](docs/rules/xieqi-hi.md),
[French 🇫🇷](docs/rules/xieqi-fr.md),
[Bengali 🇧🇩](docs/rules/xieqi-bn.md),
[Portuguese 🇵🇹](docs/rules/xieqi-pt.md),
[Urdu 🇵🇰](docs/rules/xieqi-ur.md),
[Russian 🇷🇺](docs/rules/xieqi-ru.md), and
[Japanese 🇯🇵](docs/rules/xieqi-ja.md).

The mobile app supports these fourteen interface languages through its flag selector.

## Development

The development toolchain is pinned to Rust 1.100.0 in `rust-toolchain.toml`.
Rustup installs it automatically. The minimum supported Rust version is
1.88 (Rust 2024, including let chains); CI checks both the minimum version and
current stable Rust.

```bash
cargo fmt --all --check
cargo clippy --workspace --all-targets --all-features --locked -- -D warnings
cargo test --workspace --locked
```

CI builds, installs, and tests Python wheels on Linux (x86-64 and ARM64), Windows
(x86-64), and macOS (Intel and Apple Silicon), using Python 3.9, 3.13, and 3.14.
Releases cover every Python version from 3.9 through 3.14. Linux wheels use
manylinux 2.28 (glibc 2.28 or newer).

The dependency security workflow checks `Cargo.lock` against RustSec advisories
on pushes, pull requests, every Monday, and before releases. Vulnerabilities and
advisory warnings block publication. To run it locally, install `cargo-audit`
with `cargo install cargo-audit --locked`, then run `cargo audit --deny warnings`.
Dependabot checks Cargo, Python build dependencies, and GitHub Actions monthly.

## Play

### Mobile prototype

The Flutter app is in [`mobile/flutter_app`](mobile/flutter_app), with human or
computer players on either side. It uses the Rust rules through Flutter Rust
Bridge, with a screen-fitting SVG board, cycling example moves and support
previews, undo, and movetext saving/restoring. See the
[mobile setup and device testing guide](mobile/flutter_app/README.md) for
Android/Linux and iOS/macOS instructions.

### Command line

You can play Xieqi from the command line with the Rust CLI:

```bash
cargo run --release -p xieqi-cli -- play
```

For repeated use, you can also install the CLI:

```bash
cargo install --path crates/xieqi-cli --locked
xieqi play
```

Examples:

```bash
cargo run --release -p xieqi-cli -- play normal human machine
cargo run --release -p xieqi-cli -- play think machine machine
```

This starts an interactive game. Moves use the format `a1-b3`.

Game scores can also be written in a simple PGN-like movetext:

```text
1. h1-d3 h8-d6 2. a1-d4
```

You can format a move list as movetext with:

```bash
cargo run --release -p xieqi-cli -- record h1-d3 h8-d6 a1-d4
```

Useful commands inside the CLI:

- `moves` lists legal moves
- `hint` asks the engine for a recommendation
- `svg a1-b3` shows an annotated SVG for a move
- `quit` exits the game

You can also access the engine from Python:

```python
import xieqi_python as xieqi

position = xieqi.Position.initial()
print(position.ascii_board())
print(position.legal_moves())

move = position.best_move(2)
if move is not None:
    position.apply_move(move)
    print(position.ascii_board())
```

For more details, see [crates/xieqi-cli/README.md](crates/xieqi-cli/README.md) and
[crates/xieqi-python/README.md](crates/xieqi-python/README.md).

## Releasing

Explicit release workflows publish from a verified commit on `main` for:

- `xieqi-core`, `xieqi-engine`, and `xieqi-render` on `crates.io`
- `xieqi-python` on PyPI

Before the first release, configure:

- a GitHub Actions secret `CARGO_REGISTRY_TOKEN` for `crates.io`
- a PyPI Trusted Publisher for `xieqi-python` and the `pypi` GitHub environment

Release details are collected in [RELEASING.md](RELEASING.md), and user-facing
changes in [CHANGELOG.md](CHANGELOG.md).
