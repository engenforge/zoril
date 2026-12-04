# Installing and Building Zoril

This guide covers installing prebuilt Zoril releases, building from source (either via the C99 bootstrap seed or existing release binaries), and customizing installation paths. For a quick overview, see [README.md](README.md); for using Zoril once installed, see [Getting Started](doc/getting_started.md).

## Installing a Prebuilt Release (Linux x86-64)

Each release publishes an installable binary tarball named `zoril-<version>-linux-x86_64.tar.xz` located at `https://get.engenforge.com/zoril/<version>/`: the compiler, `zilc`, `zbuild`, the runtime, the standard library, the documentation and the man pages - what `make install` installs. The binaries are static and use no libc, so the archive runs on any x86-64 Linux distribution, and it is relocatable: the compiler finds its standard library and runtime relative to its own location, so it works wherever it is extracted.

You also need QBE 1.3 or newer and binutils (`as`, `ld`) on your `PATH`; [Dependencies](doc/dependencies.md) has package names.

Set `PREFIX` once; the examples below and in [Getting Started](doc/getting_started.md) use it. `$HOME/.local` installs for you alone; `/usr/local` installs for every user (run the `mkdir` and `tar` lines with `sudo`). Download the archive and the release's `SHA256SUMS`, check one against the other, and extract it into `$PREFIX`, which gives the same layout as `make install` (`bin/`, `lib/zoril/`, `share/`). Extracting needs `xz`, which most systems have, and `$PREFIX/bin` should be on your `PATH`:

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

The binaries find their standard library and runtime relative to their own location, so the archive also works extracted anywhere else with its `bin/` on your `PATH`. To uninstall, remove the files the archive lists: `tar -tJf zoril-$v-linux-x86_64.tar.xz | sed 's|^[^/]*/||' | grep -v '/$' | (cd "$PREFIX" && xargs rm -f)`.

The same files are mirrored on each release's page at [GitLab](https://gitlab.com/engenforge/zoril/-/releases) and [GitHub](https://github.com/engenforge/zoril/releases); in the commands above, replace `https://get.engenforge.com/zoril/$v/` with `https://gitlab.com/engenforge/zoril/-/releases/v$v/downloads/` or `https://github.com/engenforge/zoril/releases/download/v$v/`.

Then continue with [Getting Started](doc/getting_started.md).

## Getting the Source

The project website is [git.engenforge.com/zoril](https://git.engenforge.com/zoril), and the primary repository is:

```sh
git clone https://git.engenforge.com/zoril.git
```

The repository is mirrored at `https://gitlab.com/engenforge/zoril.git` and `https://github.com/engenforge/zoril.git`. Each release's source archive is `https://get.engenforge.com/zoril/<version>/zoril-<version>.tar.xz`; the binary archive and the `SHA256SUMS` file are in the same directory. The release archives are byte-reproducible ([Reproducible Builds](doc/reproducible_builds.md)).

Note: the source archives that GitLab and GitHub generate automatically are not the release archives. They are not reproducible and will not match `SHA256SUMS`, so download the release archives from the links above and check them against `SHA256SUMS`.

## Building

Zoril supports two build pathways depending on whether you are bootstrapping from source or using an existing release binary:

### Option 1: Bootstrap from Scratch (Source-Only)

Builds the entire toolchain starting from the C99 bootstrap compiler (`bootstrap/stage0-c`), building the frozen compiler snapshot (`bootstrap/stage1`), and finally compiling the self-hosted compiler to fixpoint.

**Core Dependencies:**

- **C Compiler:** Any C99-compliant compiler (`gcc`, `clang`, or `cproc`) — needed only to compile the initial bootstrap seed
- **GNU Make:** GNU make 4.x (`make` on Linux, `gmake` on the BSDs)
- **QBE:** `qbe` backend compiler, **release 1.3 or newer** (older releases refuse the long symbols Zoril writes; `make` checks this and says so)
- **GNU binutils:** `as` (assembler) and `ld` (linker)
- **POSIX Shell & Utilities:** `awk`, `sed`

You can verify build dependencies on your machine before the first build by running:

```sh
./scripts/check_deps.sh build
```

Package names for these tools on common distributions are in [Dependencies](doc/dependencies.md).

_(Note: Running `make test` additionally requires `flock`, `mkfifo` and an `xargs` that takes `-P` (in `util-linux`, `coreutils` and `findutils` on Linux; BusyBox has all three) for its parallel test runner, until `tools/ztest`, the runner written in Zoril, replaces it. Optional tools such as `lua` 5.3 or newer (used for multi-module incremental benchmarks and fuzzers), `rustc`, `zig`, or `hare` are skipped automatically when not installed; see the [Developer Guide](doc/developer_guide.md).)_

**Build Commands:**

```sh
# (Durations measured on a reference 8-core AMD Ryzen 7 3700X; times will vary by system)
make            # builds stage0-c, stage1, build/zoril, zilc, zbuild and the runtimes (~1 min)
make test       # standard verification suite (~2 mins; requires flock, mkfifo and xargs -P)
sudo make install # install toolchain to /usr/local (see Installation below)
```

_(Note: `make test` reports 1 expected skip in the `stage0c-functional` gate (`repro_bootstrap_find_impl.zrl`). This tracks a known edge case in the frozen C99 bootstrap seed documented in [KNOWN_ISSUES.md](KNOWN_ISSUES.md) (Bug #14), where a local variable named `ast` misresolves when importing `ast.zrl`. It has zero impact on the bootstrap process or normal compilation.)_

`build/zoril` is built from `src/` by a two-stage bootstrap: the C compiler in `bootstrap/stage0-c/` builds the frozen compiler snapshot in `bootstrap/stage1/`, which builds `src/`. After that, `build/zoril` rebuilds `src/` itself to fixpoint. See [Getting Started](doc/getting_started.md).

**Minimal Bootstrap Stack (`cproc` + `mcpp` + `musl`):**

Zoril also optionally supports a minimal C bootstrap target (`minimal` in `bootstrap/stage0-c/`) using only:

- **`cproc`:** A small, fast C99 compiler targeting QBE.
- **`mcpp`:** A lightweight, standalone C preprocessor (alternatively `tcc -E` via `MINIMAL_CPP="tcc -E"`).
- **`musl`:** Minimal C standard library headers.

Package names for these tools are in [Dependencies](doc/dependencies.md). To build the bootstrap seed using this minimal toolchain:

```sh
make -C bootstrap/stage0-c minimal
make                                      # builds stage1 and self-hosted zoril using the minimal seed
```

### Option 2: Build Using Release Binaries (Fast Rebuild)

If you have pre-compiled `zoril` and `zilc` binaries - the `bin/` directory of the [prebuilt release](#installing-a-prebuilt-release-linux-x86-64) has both - you can build the self-hosted compiler directly in seconds without needing a C compiler.

**Dependencies:**

- **Pre-built Zoril Binaries:** `zoril` and `zilc` (available in `$PATH` or downloaded locally)
- **GNU Make:** GNU make 4.x (`make` on Linux, `gmake` on the BSDs)
- **QBE:** `qbe` backend compiler
- **GNU binutils:** `as` and `ld`
- _(No C compiler or libc build tools required!)_

**Build Commands:**

```sh
# If zoril and zilc are already installed on your system $PATH:
make SYSTEM_ZORIL=1

# Or point make to a directory containing downloaded seed binaries:
make ZORIL_SEED=/path/to/downloaded

# Or place downloaded binaries into build/ and complete the toolchain build:
mkdir -p build
cp /path/to/downloaded/zoril /path/to/downloaded/zilc build/
make            # builds the runtimes and zbuild with the copied binaries (seconds)
# Note: to rebuild src/ into build/zoril using those copied binaries, touch src/main.zrl first:
#   touch src/main.zrl && make

# The first two end by rebuilding zoril, zilc and zbuild with themselves and checking the results are
# identical; with binaries copied into build/ run that check yourself:
make selfhost-confirm

make test
sudo make install # install toolchain to /usr/local
```

The check builds the three tools with the binaries you have, then again with the tools it just built, and requires the two builds to match. If your binaries were made by another toolchain, the self-built ones replace them.

## Installation

Once the toolchain is built (via either bootstrap or release binaries), install `zoril`, `zilc`, `zbuild`, the runtime objects, and standard library to your system:

```sh
sudo make install
```

After installation, explore the command reference and standard library manual pages:

```sh
man zoril
man zbuild
man zoril-stdlib
```

### Installed Components

| Component          | Target Path               | Description                                                  |
| :----------------- | :------------------------ | :----------------------------------------------------------- |
| **`zoril`**        | `$BINDIR/zoril`           | Self-hosted Zoril compiler frontend                          |
| **`zilc`**         | `$BINDIR/zilc`            | Intermediate representation lowerer (ZIL &rarr; QBE SSA)     |
| **`zbuild`**       | `$BINDIR/zbuild`          | High-performance incremental compilation driver              |
| **`runtime.o`**    | `$LIBDIR/zoril/runtime.o` | Native assembly runtime object                               |
| **`runtime.s`**    | `$LIBDIR/zoril/runtime.s` | Runtime assembly source                                      |
| **`stdlib/*.zrl`** | `$DATADIR/zoril/stdlib/`  | Standard library module sources                              |
| **Documentation**  | `$DOCDIR/`                | Essential user documentation (`$DATADIR/doc/zoril/`)         |
| **Manual pages**   | `$MANDIR/man{1,3,7}/`     | System manual pages (committed; installing needs no `scdoc`) |

### Customizing Paths & Staging

The `Makefile` respects standard directory variables (`PREFIX`, `DESTDIR`, `BINDIR`, `LIBDIR`, `DATADIR`, `DOCDIR`, `MANDIR`):

```sh
# User-local installation (no root privileges required):
make install PREFIX=$HOME/.local

# Distribution packaging (staged installation into a temporary root):
make install DESTDIR=/tmp/pkg-root PREFIX=/usr

# Custom library, binary, documentation, or manual page locations:
make install PREFIX=/usr BINDIR=/usr/bin LIBDIR=/usr/lib64 DOCDIR=/usr/share/doc/zoril MANDIR=/usr/share/man
```

> [!NOTE]
> `zbuild` discovers installed runtime and standard library resources using relative paths from its executable location (`../lib/zoril/runtime.o` and `../share/zoril/stdlib`). If you install into non-standard relative layouts (such as `LIBDIR=/usr/lib64` with `BINDIR=/usr/bin`), specify `--runtime /usr/lib64/zoril/runtime.o` (or `-I` for non-standard stdlib locations) when invoking `zbuild`.

### Uninstallation

To remove all installed binaries, libraries, runtime files, standard library modules, and documentation:

```sh
sudo make uninstall

# Or matching your custom PREFIX:
make uninstall PREFIX=$HOME/.local
```

## Compile pipeline

### Using `zbuild` (Recommended)

`zbuild` automatically discovers the installed runtime and standard library relative to its executable (`exe/../lib/zoril/runtime.o` and `exe/../share/zoril/stdlib`). In standard installation layouts (`$PREFIX/bin`, `$PREFIX/lib/zoril`, `$PREFIX/share/zoril`), no extra path flags are needed:

```sh
zbuild main.zrl -o myprog
```

### Manual Compile Pipeline

A `.zrl` source compiles through these stages:

```text
zoril -I <stdlib>  --emit-zil  ->  zilc  ->  qbe  ->  as  ->  ld  (with runtime.o)
    (Zoril)            ZIL       (ZIL→SSA)  (host)  (host)  (host)
```

1. **Frontend:** `zoril -I $PREFIX/share/zoril/stdlib --emit-zil -o out.zil file.zrl`
2. **IL Lowering:** `zilc out.zil out.ssa`
3. **Backend:** `qbe -o out.s out.ssa`
4. **Assembler:** `as -o out.o out.s`
5. **Linker:** `ld -o myprog $PREFIX/lib/zoril/runtime.o out.o`

`PREFIX` is the directory holding `lib/zoril/` and `share/zoril/`: `/usr/local` after `sudo make install`, or the one you gave `make install PREFIX=...`.
