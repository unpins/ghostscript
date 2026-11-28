# ghostscript

[Ghostscript](https://www.ghostscript.com/) — an interpreter for PostScript and PDF that renders, converts and prints them. A single self-contained binary, built natively for Linux, macOS, and Windows.

[![CI](https://github.com/unpins/ghostscript/actions/workflows/ghostscript.yml/badge.svg)](https://github.com/unpins/ghostscript/actions)
![Linux](https://img.shields.io/badge/Linux-✓-success?logo=linux&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-✓-success?logo=apple&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-✓-success?logo=windows&logoColor=white)

Part of the [unpins](https://unpins.org) catalog; install it with [`unpin`](https://github.com/unpins/unpin): `unpin install ghostscript`.

## Usage

Run the `gs` program with [unpin](https://github.com/unpins/unpin):

```bash
unpin ghostscript -sDEVICE=png16m -r150 -o page-%d.png input.pdf   # PDF -> PNG pages
unpin ghostscript -sDEVICE=pdfwrite -o output.pdf input.ps          # PostScript -> PDF
```

To install it onto your PATH:

```bash
unpin install ghostscript
```

Installing creates the `gs` command along with Ghostscript's converters, such as `ps2pdf`, `pdf2ps`, `eps2eps`, `ps2ascii` and `ps2epsi`. `unpin info ghostscript` lists them all.

```bash
ps2pdf input.ps                  # writes input.pdf
pdf2ps input.pdf output.ps
```

## Man pages

The man pages for `gs` and the converters are embedded in the binary; read one with `unpin man ghostscript`, e.g. `unpin man ghostscript ps2pdf`.

## Build locally

```bash
nix build github:unpins/ghostscript
./result/bin/gs --version
```

Or run directly:

```bash
nix run github:unpins/ghostscript -- --version
```

The first invocation will offer to add the [unpins.cachix.org](https://unpins.cachix.org) substituter so most pulls come pre-built.

## Manual download

The [Releases](https://github.com/unpins/ghostscript/releases) page has standalone binaries for manual download.

## Build notes

- **Converters:** upstream ships `ps2pdf`, `pdf2ps`, `eps2eps`, `gslp` and the rest as shell scripts that call `gs` with fixed options. Here they are names of the one `gs` binary, which builds the same command line itself when run under one of them — no shell needed, on Windows too.
- **Runtime data:** the PostScript initialization files, CMaps, ICC profiles and fonts are compiled into the binary (upstream's `COMPILE_INITS`), including the extra fonts the nixpkgs package adds (Charter, Utopia, Hershey, Cyrillic and kana sets).
- **CUPS:** the `cups`, `pwgraster`, `appleraster` and `urf` devices are built on Linux, against the CUPS client library without PAM, Avahi and libusb, which only the `cupsd` scheduler and its backends use.
- **Windows:** `gs.exe` is built with mingw-w64, with the MSYS2 project's build patch.
- **Tests:** nixpkgs' check, which renders every upstream example, runs on native builds and is skipped on cross targets the build host can't execute.
- **Pipes:** as upstream, `-sOutputFile=|command` and the `%pipe%` device hand output to a command you name; gs's default sandbox (`-dSAFER`) refuses them unless run with `-dNOSAFER`.
- **Not included:** `dvipdf`, which converts TeX's DVI files by running TeX's `dvips`, not packaged here yet; `gsbj`, whose Canon BJ-10e device upstream builds only among its deprecated contributed drivers (off in nixpkgs); the CUPS and X11 devices on macOS and Windows (off in nixpkgs on macOS; upstream's mingw build has neither); `lprsetup.sh` and `unix-lpr.sh` (setup scripts for a Unix print spooler, not converters); OCR via Tesseract (off in nixpkgs).
