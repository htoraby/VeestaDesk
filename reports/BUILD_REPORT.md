# Build Report

Session of 2026-12-17, Ubuntu 24.04 x86-64 cloud container (4 cores, 15 GB RAM).
Raw facts: `logs/build-facts.txt`. Pinned versions: `../scripts/env.sh`.

## Toolchain actually used

| Tool | Version | Source of the pin |
| --- | --- | --- |
| Rust (client) | 1.75.0 | upstream `flutter-build.yml` `RUST_VERSION` |
| Rust (server) | 1.90.0 | upstream server `build.yaml` |
| Flutter (application) | 3.24.5 + upstream `dropdown_menu` SDK patch | upstream `FLUTTER_VERSION` |
| Flutter (bridge generation) | 3.22.3 | upstream `bridge.yml` |
| flutter_rust_bridge_codegen / cargo-expand | 1.80.1 / 1.0.95 | upstream `bridge.yml` |
| vcpkg | commit `9e593bb1…` (2026.07.29), CMake 4.3.0 | upstream `VCPKG_COMMIT_ID` |
| Native libraries (vcpkg, x64-linux) | aom 3.14.1, ffmpeg 7.1.1 (amf, nvcodec), libvpx 1.15.2, libyuv, opus, libjpeg-turbo 3.2.0 | `veestadesk/vcpkg.json` |
| GCC / Clang / system CMake / Python | 13.3.0 / 18.1.3 / 3.28.3 / 3.13 | Ubuntu 24.04 |

## Baseline: unmodified upstream

Both upstream projects were built first so that upstream problems could be
told apart from problems introduced here. **There were no upstream build
failures.**

| Project | Command | Result |
| --- | --- | --- |
| rustdesk-server 1.1.16 | `cargo build --release --locked` | OK in 6 min 05 s: `hbbs`, `hbbr`, `rustdesk-utils` |
| rustdesk 1.5.5 | bridge generation, `cargo rustc --lib --release --crate-type cdylib --features hwcodec,flutter,unix-file-copy-paste,drm,drm-wake`, `build.py --flutter --skip-cargo` | OK: cargo 14 min 14 s, `rustdesk-1.5.5.deb` (28,069,254 bytes) |

## Veesta Desk builds

| Target | Result | Output |
| --- | --- | --- |
| Linux server, glibc | **built** (about 1 min incremental) | `veestadesk-hbbs`, `veestadesk-hbbr`, `veestadesk-utils` |
| Linux server, static (musl) | **built** (2 min 56 s) | same three binaries, statically linked; shipped in the release archive |
| Linux client | **built** (cargo 7-10 min with third-party crates cached, Flutter about 2 min) | `.deb`, `.rpm`, `-suse.rpm` |
| Windows client | **built** on GitHub Actions (see below) | `.exe`, `.msi`, portable zip |
| macOS, Android, iOS clients | **not built** | no SDKs / signing identities in this environment; sources reviewed only |
| Server Windows GUI (`ui/`) | **not built** | Windows-only Tauri application |
| Docker images | **not built** | deferred by the project owner |

`veestadesk-hbbs` is about 3.7 MB smaller than upstream `hbbs`: with no update
service configured the version-check code (HTTP client and TLS stack) is
unreachable and removed by link-time optimisation.

### Windows client

Flutter cannot build Windows desktop targets from Linux, so the build runs on
a GitHub Actions `windows-2022` runner
(`../.github/workflows/build-windows.yml`; the same steps live in the client
repository as `.github/workflows/veestadesk-windows.yml`). No code signing.

| Run | Outcome |
| --- | --- |
| 1 | failed restoring sources: newer git resolved the relative submodule URL against the upstream remote. Fixed in `scripts/setup/fetch-sources.sh`. |
| 2 | bridge generation and the third-party `RustDeskTempTopMostWindow` build succeeded; the Windows job failed because the runner image has no `unzip` for the pinned Flutter setup action. Fixed by adding a step. |
| 3 | **built** (native libraries 50 min, client 30 min). MSI and unpacked application correct; the self-extracting `.exe` was only 363 KB: the packer's payload-marker length constant still assumed the old 8-byte name, so the payload was never recognised and was optimised away. Fixed in `libs/portable/src/bin_reader.rs`. |
| 4 | **built, all three artifacts correct**: `veestadesk-windows-x64.exe` (25.7 MB), `veestadesk-windows-x64.msi` (26.7 MB), `veestadesk-windows-x64-portable.zip`. `veestadesk.exe --version` reports 1.5.5 on the runner. |

The Windows build was **compiled and its `--version` checked on the runner; it has not been installed or run interactively** (no remote session, installer, service or driver test on Windows). Artifacts are unsigned. The remote-printer driver step is optional in the workflow and was included in this run.

## Build errors met and fixed

| # | Where | Error | Fix |
| --- | --- | --- | --- |
| 1 | vcpkg | GitHub source-archive downloads refused by the environment (HTTP 403) | `scripts/setup/vcpkg-asset-fetch.sh` recreates the tarballs from a shallow git fetch; byte-identical, vcpkg still verifies SHA-512 |
| 2 | vcpkg | pinned vcpkg needs CMake ≥ 4.3 | private CMake 4.3.0 in `toolchains/` |
| 3 | server, client | `--locked` rejected the lock file after the package rename | `cargo update --workspace --offline` (only the workspace entries change) |
| 4 | server | build script reset the `hbb_common` submodule to the upstream commit | script no longer touches an existing submodule checkout |
| 5 | client | E0204: a `Copy` struct was given a `String` field | kept `&'static str` |
| 6 | client tests | three fixtures and one self-test still assumed the old name (digest, length, spelling) | fixtures updated; see `TEST_REPORT.md` |
| 7 | client binary | bundled OpenSSL had the path of the upstream baseline checkout compiled in (shared cargo target directory) | OpenSSL rebuilt from the product tree; found by the binary audit |

## Reproducing

```bash
scripts/setup/install-system-deps.sh
scripts/setup/install-rust.sh && scripts/setup/install-flutter.sh
scripts/setup/fetch-sources.sh          # restores the three repositories from sources/
scripts/setup/prepare-vcpkg.sh
scripts/build/build-server.sh
scripts/build/build-client-linux.sh && scripts/build/package-client-linux.sh
scripts/release/package-server.sh && scripts/release/collect-artifacts.sh
```

The restore step was verified in a clean directory: it reproduces the exact
commit hashes. Notes: the Linux client is built on Ubuntu 24.04 and needs
glibc 2.38 or newer; the vendored OpenSSL embeds the build directory path
(upstream behaviour); build date stamps make the packages non-bit-identical
between builds.
