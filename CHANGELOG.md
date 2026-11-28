# Changelog

## [Unreleased]

Initial release — Ghostscript 10.08.0 as a single self-contained binary, built
natively for Linux, macOS, and Windows.

### Added

- Builds for Linux (x86_64, aarch64, i686, armv7l, ppc64le, riscv64), macOS
  (x86_64, aarch64), and Windows.
- `ps2pdf`, `pdf2ps`, `eps2eps`, `ps2ascii`, `ps2epsi`, `gslp` and the other
  converters upstream ships as shell scripts run from the same binary, with no
  shell needed; `unpin install ghostscript` creates the commands.
- Man pages for `gs` and the converters embedded in the binary — read them with
  `unpin man ghostscript`.
