![Zoril Banner](media/logo/logo-banner.png)

# Zoril

> [!NOTE]
> This is an alpha-stage compiler (`v0.3.0`). Bugs likely exist, and breaking changes to the language, standard library, and ABI may occur before `v1.0.0`. See [Stability Statement](doc/STABILITY.md) and [Known Issues](KNOWN_ISSUES.md).

**Zoril** (Zero Overhead Regional Inference Language) is a small, self-hosted systems programming language for Linux x86-64 with Rust-inspired syntax, compile-time ownership and region checking without lifetime annotations, and mandatory runtime bounds checks. Built on [QBE](https://c9x.me/compile/) with a minimal assembly runtime (no libc), it compiles to compact static binaries with low abstraction overhead. The entire toolchain (`zoril`, `zilc`, and `qbe`—about 1.6 MB stripped) bootstraps from scratch in about a minute on an 8-core desktop, whereas a full Stage 2 build of `rustc` with LLVM from source (~690k lines of Rust plus millions of lines of C++) typically takes hours.

See [Tour of Zoril](doc/tour.md) for a walkthrough of the language, [Why Zoril](doc/vision/why_zoril.md) for design goals, and [What Zoril Checks](doc/SAFETY.md) for what is enforced today.

## Example

Ownership, slices, and deterministic resource cleanup with `defer` without lifetime parameter syntax:

```zoril
import "io.zrl";
import "os/linux.zrl" as os_linux;
use io::{Error, close, read};
use os_linux::open;

// Reads the start of a file into buf; the descriptor is closed on every return path
fn read_header(path: [u8], buf: [mut u8]) -> Result<u64, Error> {
    let fd = match open(path, 0, 0) {
        Ok(fd) => fd,
        Err(e) => { return Result.Err(e); },
    };
    defer close(fd);

    let n = match read(fd, buf) {
        Ok(n) => n,
        Err(e) => { return Result.Err(e); },
    };
    return Result.Ok(n as u64); // close runs here, and on the Err return above
}
```

## Quick Start

Requires QBE 1.3+ and GNU binutils (`as`, `ld`) on `PATH` (see [Dependencies](doc/dependencies.md)).

### Install a Prebuilt Release (Linux x86-64)

Download `zoril-<version>-linux-x86_64.tar.xz` and `SHA256SUMS` from [get.engenforge.com/zoril](https://get.engenforge.com/zoril/) (or the [GitHub](https://github.com/engenforge/zoril/releases) / [GitLab](https://gitlab.com/engenforge/zoril/-/releases) mirrors), verify the checksum, and extract into your prefix:

```sh
PREFIX=$HOME/.local
v=<version>
curl -LO https://get.engenforge.com/zoril/$v/zoril-$v-linux-x86_64.tar.xz
curl -LO https://get.engenforge.com/zoril/$v/SHA256SUMS
grep linux-x86_64 SHA256SUMS | sha256sum -c -
mkdir -p "$PREFIX"
tar -xJf zoril-$v-linux-x86_64.tar.xz -C "$PREFIX" --strip-components=1
zoril --version
```

### Build from Source

```sh
git clone https://git.engenforge.com/zoril.git
cd zoril
./scripts/check_deps.sh build
make
sudo make install
```

Compile a program with `zbuild`:

```sh
zbuild main.zrl -o myprog
```

For minimal `cproc`/`musl` bootstraps, fast rebuilds from release binaries, custom `PREFIX`/`DESTDIR` packaging, and the manual compile pipeline, see [INSTALL.md](INSTALL.md).

## Documentation

- **Start here:** [Getting Started](doc/getting_started.md) · [Tour of Zoril](doc/tour.md) · [Installing & Building](INSTALL.md)
- **Safety & Stability:** [What Zoril Checks](doc/SAFETY.md) · [Safety Model](doc/spec/safety_model.md) · [Stability Statement](doc/STABILITY.md) · [Known Issues](KNOWN_ISSUES.md)
- **Design & Benchmarks:** [Why Zoril](doc/vision/why_zoril.md) · [Zero Overhead](doc/zero_overhead.md) · [Language Comparison](doc/language/language_comparison.md) · [Roadmap](doc/ROADMAP.md)
- **Reference:** [Surface Syntax](doc/spec/surface_syntax.md) · [Standard Library](doc/spec/standard_library.md) · [Developer Guide](doc/developer_guide.md)

## Repository layout

- `src/` — self-hosted compiler frontend (lexer, parser, AST, ZIR, verification pass, ZIL emitter, formatter).
- `stdlib/` — Zoril standard library (core primitives, I/O, collections, strings, iterators).
- `tools/` — compiler tools (`zilc` ZIL-to-QBE lowerer, `zbuild` incremental driver, `ztest`).
- `rt/` — minimal Linux x86-64 assembly runtime (`rt/runtime.s`).
- `bootstrap/` — frozen C99 (`stage0-c`) and Zoril (`stage1`) seed compilers; see [bootstrap/README.md](bootstrap/README.md).
- `tests/` & `corpus/` — test suites and validation programs (`make test` runs the full suite).
- `bench/` — cross-language benchmarks, safety-matrix probes, and differential fuzzer.
- `doc/` — guides, specifications (`doc/spec/`), and design notes.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to submit changes, [Developer Guide](doc/developer_guide.md) for verification gates (`make test`, `make preflight-changed`), and [SECURITY.md](SECURITY.md) for reporting vulnerabilities privately.

## AI Policy

The Zoril language was developed with significant AI assistance.

AI-assisted contributions are welcome, however contributions should be in small, focused changes.

## License

MIT License. Copyright (c) 2026 Engenforge LLC — see [LICENSE](LICENSE) and [NOTICE](NOTICE).
