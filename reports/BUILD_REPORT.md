# Build Report

Sessions of 2026-12-17 to 2026-12-19, Ubuntu 24.04 x86-64 cloud container
(4 cores, 15 GB RAM). Raw facts: `logs/build-facts.txt`; the round-5 rebuilds
of 2026-12-18 are in `logs/*-r5.log` and `logs/server-build-changeid.log`;
the round-6 rebuilds (2026-12-19) are in `logs/*-r6.log`; the round-7
rebuilds (2026-12-19, version 1.5.6) are in `logs/*-r7.log`.
Pinned versions: `../scripts/env.sh`.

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
| Linux client | **built** (cargo 7-10 min with third-party crates cached, Flutter about 2 min) | `.deb`, `.rpm`, `-suse.rpm`; version 1.5.6 since round 7 |
| Windows client | **built** on GitHub Actions; the files in `artifacts/` are from run 8 (version 1.5.6, with the update settings), see below | `.exe`, `.msi`, portable zip |
| macOS, Android, iOS clients | **not built** | no SDKs / signing identities in this environment; sources reviewed only |
| Server Windows GUI (`ui/`) | **not built** | Windows-only Tauri application |
| Docker images | **not built** | deferred by the project owner |

### Round 7 rebuild (2026-12-19) — current artifacts

After the owner's decisions of 2026-12-19: client self-update from the
company's own server (not GitHub Releases), a release signing key created
in this session at the owner's request, artwork proposal A confirmed. The
**product version is now 1.5.6** (upstream base still 1.5.5): clients
only update to a *higher* version, and 1.5.6 is the first release that
contains the update settings, so installations of 1.5.5 have to be
upgraded by hand once. Set with `scripts/release/set-version.sh`.

What the new code does (details in `../documentation/`):

- **Client:** GETs `http://vd.veesta.net:21114/updates/latest.json` (no
  device information is sent; the upstream code POSTed OS, architecture
  and fingerprint). Every release URL must lie exactly under the
  compiled-in base, the metadata must carry an Ed25519 signature that
  verifies with the compiled-in release public key
  (`hbb_common/src/branding.rs`, key id `2026-ed25519-main`), and the
  installer must match the signed size and SHA-256 before it is run.
  Plain HTTP is tolerated for that reason (`UpdateReleaseBase` in
  `veestadesk/src/common.rs`). GitHub Releases remain available as a
  build-time shorthand (`VEESTADESK_UPDATE_GITHUB_REPO`). Unreachable
  legacy-UI code that would have downloaded without verification was
  removed. Linux has no self-install (notice and download link only).
- **Server:** `veestadesk-hbbs` serves the update files read-only on TCP
  port − 2 (21114) from `<data dir>/updates` (`--updates-dir`, `none`
  disables it). New `deploy/linux/publish-update.sh`; `backup.sh` leaves
  `updates/` out by default. No new dependency (axum and tower-http were
  already in `Cargo.toml`; `Cargo.lock` unchanged). This is why
  `veestadesk-hbbs` is about 1.4 MB larger than in round 6.
- **Release tooling (workspace):** `scripts/release/set-version.sh`,
  `make-update-bundle.sh` (signs with the secret key taken from the
  environment only, then verifies against the public key compiled into
  the clients), `server-upgrade.sh` (one-step update or migration of an
  existing server, see `RELEASE_REPORT.md`).

Sources: client 22 commits (`ee012b1`), server 12 (`5680ddc`), hbb_common
8 (client branch) / 9 (server branch), see `../sources/SOURCES.txt`; this
repository at commit `6a73e00`.

| Target | Command / log | Result |
| --- | --- | --- |
| Linux client | `scripts/build/build-client-linux.sh`, `logs/client-build-r7.log` | **built**, exit 0: cargo 7 min 41 s, Flutter bundle, `veestadesk-1.5.6.deb` 28,075,678 bytes |
| Linux client RPMs | `scripts/build/package-client-linux.sh`, `logs/client-package-r7.log` | **built**: `veestadesk-1.5.6-0.x86_64.rpm` and `…-suse.rpm` (34 MB each); not installed |
| Linux server, glibc | `logs/server-build-r7.log` | **built**, exit 0 (58.23 s): `veestadesk-hbbs` 7,221,336 bytes, `veestadesk-hbbr` 3,269,080, `veestadesk-utils` 472,528. Used for the server tests and the integration test |
| Linux server, static (musl) | `logs/server-build-musl-r7.log` | exit 0; the logged invocation found the target already up to date (0.26 s), so the compile itself is not in the log. Packaged in `../artifacts/server/linux/` (`veestadesk-hbbs` 7,363,584 bytes, `veestadesk-hbbr` 3,377,168, `veestadesk-utils` 574,144; archive 4,870,897 bytes). These packaged binaries passed the server smoke tests and, inside the archive, the deployment test (see `TEST_REPORT.md`) |
| Legacy Sciter UI, compile check | — | **not repeated** in round 7 (last: round 5, exit 0) |
| Windows x64 and x86, 1.5.6 | GitHub Actions run 8 (id 50395557617, commit `6a73e00`) | **built**: both jobs succeeded on the first attempt (see below) |
| Update bundle 1.5.6 (`artifacts/updates/veestadesk-update-bundle-1.5.6.tar.gz`) | `scripts/release/make-update-bundle.sh` | **made** from the run-8 Windows installers: 65,341,193 bytes, signature verified against the public key compiled into the clients; accepted by the server's `publish-update.sh` in a staging directory; **not published** on the real server |

**Run 8 (id 50395557617, commit `6a73e00`, version 1.5.6): both jobs
succeeded on the first attempt.** Files in `../artifacts/client/windows/`:
`veestadesk-windows-x64.exe` 26,231,296 bytes, `veestadesk-windows-x64.msi`
26,738,419 bytes, `veestadesk-windows-x64-portable.zip` 35,645,237 bytes,
`veestadesk-windows-x86.exe` 13,729,280 bytes (legacy Sciter UI) and
`veestadesk-windows-x86-portable.zip` 19,440,948 bytes. The workflow's own
checks passed on the runner (32-bit PE check for x86; `veestadesk.exe
--version` equal to 1.5.6 for both), so the Windows-only update code
compiled; it has not been run. Checked here afterwards by string search:
x64 `libveestadesk.dll` and x86 `veestadesk.exe` both contain
`vd.veesta.net:21116`, the update base `vd.veesta.net:21114/updates`, the
release public key, the key id `2026-ed25519-main`, the server public key
and `1.5.6`. The update bundle
(`../artifacts/updates/veestadesk-update-bundle-1.5.6.tar.gz`, 65,341,193
bytes, SHA-256
`251538dfb9949309bc722396e9ab5adf810e310096b6989fbc086bf64a400d60`, also in
the `.sha256` file next to it) was made from these installers; see
`RELEASE_REPORT.md`. Branding audit with all round-7 artifacts: PASS, 0
unexplained (`logs/branding-audit-r7.log`). Not installed or run on
Windows; unsigned (no Authenticode).

### Round 6 rebuild (2026-12-19)

After the owner's requests of 2026-12-19: built-in server addressed by host
name (`vd.veesta.net:21116` / `:21117`, same public key; internal default
only, never shown in the UI or written to settings); the legacy Sciter UI
no longer suggests setting up an own server (translation key removed from
all languages); artwork proposal A applied to the masters, pending the
owner's choice (`../documentation/BRANDING_GUIDE.md` §7.1; the owner chose A
in round 7). Sources:
client 20 commits (`b6171df`), server 11 (`fc6cb6e`), hbb_common 6 (client
branch) / 7 (server branch), see `../sources/SOURCES.txt`.

| Target | Command / log | Result |
| --- | --- | --- |
| Linux client | `scripts/build/build-client-linux.sh`, `logs/client-build-r6.log` | **built**, exit 0: cargo 7 min 16 s, Flutter bundle, `veestadesk-1.5.5.deb` 28,069,066 bytes |
| Linux client RPMs | `scripts/build/package-client-linux.sh`, `logs/client-package-r6.log` | **built**: `veestadesk-1.5.5-0.x86_64.rpm` and `…-suse.rpm` (34 MB each); not installed |
| Linux server, glibc | `logs/server-build-r6.log` | **built**, exit 0 (1 min 24 s): `veestadesk-hbbs` 5,852,152 bytes, `veestadesk-hbbr` 3,269,080, `veestadesk-utils` 472,528. Used for the server tests and the integration test |
| Linux server, static (musl) | `logs/server-build-musl-r6.log` | **built**, exit 0 (1 min 06 s); packaged in `../artifacts/server/linux/` (`veestadesk-hbbs` 5,990,528 bytes, `veestadesk-hbbr` 3,377,168, `veestadesk-utils` 574,144). These packaged binaries passed the server smoke tests (see `TEST_REPORT.md`) |
| Legacy Sciter UI, compile check | — | **not repeated** in round 6 (last: round 5, exit 0) |
| Windows x64 and x86 | GitHub Actions run 7 (run 6 was cancelled because of runner network failures) | **built** (both jobs succeeded), see below |

### Round 5 rebuild (2026-12-18)

After the changes of 2026-12-18 (company server compiled in as the default, Change ID
in the server, `<id>@vd` alias, About page simplified, account pages hidden
without an API server, new placeholder icon; see
`../documentation/CLIENT_CONFIGURATION.md` and `SERVER_CONFIGURATION.md`):

| Target | Command / log | Result |
| --- | --- | --- |
| Linux client | `scripts/build/build-client-linux.sh`, `logs/client-build-r5.log` | **built**, exit 0: cargo 8 min 04 s, Flutter bundle, `veestadesk-1.5.5.deb` 28,068,218 bytes |
| Linux client RPMs | `scripts/build/package-client-linux.sh`, `logs/client-package-r5.log` | **built**: `veestadesk-1.5.5-0.x86_64.rpm` and `…-suse.rpm` (34 MB each); not installed |
| Linux server, glibc | `logs/server-build-changeid.log` | **built**, exit 0 (incremental, 32.80 s): `veestadesk-hbbs` 5,852,152 bytes, `veestadesk-hbbr` 3,269,080, `veestadesk-utils` 472,528. Used for the server and integration tests |
| Linux server, static (musl) | `logs/server-build-musl-r5.log` | **built**, exit 0 (1 min 09 s); these binaries are the ones packaged in `../artifacts/server/linux/` |
| Legacy Sciter UI, compile check | `cargo check --release --features inline`, `logs/sciter-check-r5.log` | exit 0 (3 min 39 s, warnings only). A **compile check on Linux only**, not a Windows build and not a run of the Sciter UI |
| Windows x64 and x86 | GitHub Actions run 5 | **built** (both jobs succeeded), see below |

Up to round 6, `veestadesk-hbbs` was about 3.7 MB smaller than upstream
`hbbs`: with no update service configured the version-check code (HTTP
client and TLS stack) is unreachable and removed by link-time
optimisation. Since round 7 it also contains the update file service on
TCP 21114, which accounts for most of its growth (5,852,152 → 7,221,336
bytes, glibc build).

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
| 5 | **built (see the paragraph below).** Run id 50343606548 on commit `34f4244` (round-5 sources: built-in server, new icon). Jobs: `build-windows` (x64) and the new `build-windows-x86` (32-bit, legacy Sciter UI, bundles the third-party `sciter.dll`). Both jobs succeeded. |
| 6 | Run id 50375817485 on commit `b5bc490` (round-6 sources: host-name built-in server, artwork A, legacy UI without the own-server prompt). x86 succeeded; x64 was lost twice to the runner's connection to the release host that serves the custom Flutter engine archive (first attempt: "connection refused" in the engine download step; re-run: the same step stalled for more than 17 minutes) — a network problem on the runner, not a build error. **Cancelled; none of its files are used.** The workflow was then hardened (commit `b0e5263`): downloads use curl with retries, a connect timeout and a stall limit, and the engine step has a 20-minute limit. |
| 7 | **built (see the paragraph below).** Run id 50383101592 on commit `b0e5263` (same client/server sources as run 6: client `b6171df`, server `fc6cb6e`). Both jobs succeeded. |
| 8 | Run id 50395557617 on commit `6a73e00` (round-7 sources: version 1.5.6 with the update settings; client `ee012b1`, server `5680ddc`); jobs x64 and x86. **Both jobs succeeded on the first attempt** (see "Round 7 rebuild" above). |

**Run 7 (id 50383101592, commit `b0e5263`): both jobs succeeded.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,214,400 bytes, `veestadesk-windows-x64.msi` 26,734,323 bytes, `veestadesk-windows-x64-portable.zip` 35,628,814 bytes. x86 (legacy Sciter UI): `veestadesk-windows-x86.exe` 13,699,584 bytes and `veestadesk-windows-x86-portable.zip` 19,399,636 bytes, which includes the third-party `sciter.dll`. The workflow's own checks passed on the runner (32-bit PE check for x86, `veestadesk.exe --version` equal to 1.5.5 for both). Checked here afterwards by string search: x64 `libveestadesk.dll` contains `vd.veesta.net:21116`, `vd.veesta.net:21117`, the server public key and `www.veesta.com`, and no `2.144.25.25`; x86 `veestadesk.exe` contains `vd.veesta.net:21116`, the key and `www.veesta.com`, no `2.144.25.25` and no "set up your own server" text (the relay default does not appear as one literal string in the x86 binary — the compiler emitted it as inline constants; the relay address is in any case derived from the ID server host when the server does not announce one). Branding audit with all round-6 artifacts: 0 unexplained (`logs/branding-audit-r6.log`). Not installed or run interactively on Windows; unsigned.

**Run 5 (id 50343606548, commit `34f4244`, 2026-12-18): both jobs succeeded.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,171,904 bytes, `veestadesk-windows-x64.msi` 26,672,883 bytes, `veestadesk-windows-x64-portable.zip`. x86 (legacy Sciter UI, first run of the new job): `veestadesk-windows-x86.exe` 13,650,944 bytes (PE32, Intel 80386) and `veestadesk-windows-x86-portable.zip`, which includes the third-party `sciter.dll`. The workflow's own checks passed on the runner (32-bit PE check, `veestadesk.exe --version` equal to 1.5.5). Checked here afterwards: the default ID server, its public key and `www.veesta.com` are present as strings in `libveestadesk.dll` (x64) and `veestadesk.exe` (x86); branding audit with all artifacts: 0 unexplained. Not installed or run interactively on Windows; unsigned.

The Windows build was **compiled and its `--version` checked on the runner; it has not been installed or run interactively** (no remote session, installer, service or driver test on Windows). Artifacts are unsigned. The remote-printer driver step is optional in the workflow and was included in run 4.

The Windows files currently in `../artifacts/client/windows/` are those
of **run 8** (x64 and 32-bit): round-7 sources, **version 1.5.6, with the
update settings**. They replace the run-7 files (round-6 sources, version
1.5.5, without the update settings), which had replaced the run-5 files
(old icon, IP-address default); run 6 was cancelled because of runner
network failures.

The 32-bit job (`build-windows-x86`) builds the legacy Sciter UI because
Flutter has no 32-bit Windows target (as upstream's
`build-for-windows-sciter` job does), and downloads the proprietary
`sciter.dll` (x32) from `c-smile/sciter-sdk` at a pinned commit into its
package; its redistribution terms must be confirmed by the owner (see
`KNOWN_ISSUES.md`). On Linux, only the compile check above has been done
for that code path.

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
# update bundle, after the Windows CI run; the secret signing key is read
# from the environment (VEESTADESK_UPDATE_ED25519_SEED) only
scripts/release/make-update-bundle.sh --version X.Y.Z
```

The version is set with `scripts/release/set-version.sh X.Y.Z` before
building (a release offered to clients must be higher than what they run).

The restore step was verified in a clean directory: it reproduces the exact
commit hashes. Notes: the Linux client is built on Ubuntu 24.04 and needs
glibc 2.38 or newer; the vendored OpenSSL embeds the build directory path
(upstream behaviour); build date stamps make the packages non-bit-identical
between builds.
