# Project Status — Veesta Desk

_Last updated: 2026-12-19 (round 7: version 1.5.6, client self-update from
the company's own server with a signed release tree, update file service in
`veestadesk-hbbs` on TCP 21114, release and server-upgrade tooling, artwork
A confirmed; Windows run 8 built, 1.5.6 update bundle made, round-7
branding audit PASS; the company server itself not yet updated). This file is the hand-over
document: a new session should be able to continue from here without redoing
finished work._

## 1. What this project is

Veesta Desk is a rebranded derivative of the open-source RustDesk remote
desktop software: a client (`veestadesk`) and a self-hosted server
(`veestadesk-server`). Company web domain: **veesta.com** (the owner's
instruction: every `rustdesk.com` site/domain maps to the same host and path
under `veesta.com`).

## 2. Selected upstream versions

| Component | Upstream | Tag | Commit | Tag date |
| --- | --- | --- | --- | --- |
| Client | https://github.com/rustdesk/rustdesk | `1.5.5` | `c8fcee54fa301850cbe22190e0c2dc38ba4f67bf` | 2026-12-08 |
| Server | https://github.com/rustdesk/rustdesk-server | `1.1.16` | `73523b31cfd25d77dee862e6fc9f5e1fb5e485ef` | 2026-07-21 |
| hbb_common (client submodule) | https://github.com/rustdesk/hbb_common | — | `4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae` | |
| hbb_common (server submodule) | https://github.com/rustdesk/hbb_common | — | `83419b6549636ee39dacef7776c473f5802e08d6` | |

Sources acquired 2026-12-17T21:36Z. Both are the newest release tags at that
time. Upstream `rustdesk-server` master has 27 commits after 1.1.16 that are
not in any release yet, several of them security hardening (key file
permissions #705, message size bounds #747, relay UUID validation, rustls
update #761); they are **not** included (see `KNOWN_ISSUES.md`).

## 3. Workspace layout

```
VeestaDesk/                    this repository (htoraby/VeestaDesk, branch claude/nifty-lovelace-qbp4uf)
  veestadesk/                  client repo   (branch veestadesk on tag 1.5.5; remote "upstream")      NOT tracked here
  veestadesk-server/           server repo   (branch veestadesk on tag 1.1.16; remote "upstream")     NOT tracked here
  hbb_common/                  fork of hbb_common (branches veestadesk-client, veestadesk-server)     NOT tracked here
  sources/                     incremental git bundles + patch series of the three repos (the durable copy)
  branding/                    artwork masters (proposal A, chosen by the owner), options/ A–D, asset manifest
  scripts/env.sh               pinned versions and paths
  scripts/setup|build|test|release|branding
  toolchains/                  Flutter SDKs, vcpkg, cargo target dir, baseline builds (not tracked)
  artifacts/                   release binaries and packages
  documentation/  reports/
```

Both projects use `libs/hbb_common` as a submodule whose `.gitmodules` URL is
the relative `../hbb_common` (resolves to the sibling fork locally and to a
sibling repository on a Git host).

## 4. Toolchain (pinned in `scripts/env.sh`, taken from upstream CI)

Ubuntu 24.04 x86-64; Rust 1.75.0 (client) and 1.90.0 (server); Flutter 3.24.5
(+ upstream `dropdown_menu` SDK patch) for the app and Flutter 3.22.3 for bridge
generation; flutter_rust_bridge_codegen 1.80.1, cargo-expand 1.0.95; vcpkg
commit `9e593bb1…` (2026.07.29) with CMake 4.3.0; GCC 13.3, Clang 18.1.

Environment quirk: GitHub *archive tarball* downloads are blocked here while
git clones work. `scripts/setup/vcpkg-asset-fetch.sh` rebuilds those tarballs
from a shallow git fetch (byte-identical; vcpkg still verifies SHA-512).

## 5. Done so far

| Area | State |
| --- | --- |
| Source acquisition, upstream remotes, submodules | done |
| Build environment + setup scripts | done, all used for real |
| Baseline (unmodified upstream) server build | **OK** — `hbbs`, `hbbr`, `rustdesk-utils` 1.1.16 (6 min) |
| Baseline (unmodified upstream) client build | **OK** — `rustdesk-1.5.5.deb` 28,069,254 bytes (cargo 14 min + Flutter) |
| Branding architecture (`libs/hbb_common/src/branding.rs`) | done |
| Rule-driven rebranding of client and server | done (`scripts/branding/`) |
| Temporary artwork + generator | done (`branding/`, `scripts/branding/generate-assets.py`) |
| Branded server build | **OK** — `veestadesk-hbbs`, `veestadesk-hbbr`, `veestadesk-utils` 1.1.16 |
| Branded client build | **OK** — `veestadesk-1.5.5.deb` 28,088,674 bytes (session 1); round 5: 28,068,218 bytes; round 6: 28,069,066 bytes; round 7: `veestadesk-1.5.6.deb` 28,075,678 bytes |
| Server smoke test (`scripts/test/run-server-tests.sh`) | **32/32 pass** (round 7, glibc build); **31/31 pass** on the packaged static binaries (round 7, `--no-cargo`) |
| Server deployment test (`scripts/test/test-server-deploy.sh`) | **49/49 pass** (round 7, round-7 archive; first re-run since 40/40 on 2026-12-17; covers the update file service) |
| Client↔server integration test (`scripts/test/integration-test.sh`) | **28/28 pass** (round 7: 1.5.6 `.deb` + glibc server build) |
| Self-update end-to-end test (`scripts/test/update-e2e-test.sh`) | **9/9 pass** (round 7; update notice on Linux, stand-in 1.5.7 release, private network namespace) |
| Server upgrade script test (`scripts/test/test-server-upgrade.sh`) | **97/97 pass** in the main session (no Docker daemon, Docker cases not run); 119/119 reported by the sub-agent that wrote it (with Docker); systemd and pm2 paths never executed |
| Branding audit (`scripts/test/branding-audit.py`) | round 6: **PASS, 0 unexplained** (sources and all round-6 artifacts incl. Windows run 7, `logs/branding-audit-r6.log`); round 7: **PASS, 0 unexplained** (sources and all round-7 artifacts: Linux 1.5.6 packages, server binaries, Windows run 8; `logs/branding-audit-r7.log`) |
| Windows client (GitHub Actions) | run 8 built (1.5.6, id 50395557617, both jobs succeeded on the first attempt; files in `artifacts/`); not installed or run on Windows; unsigned |
| Server systemd units + management scripts (`veestadesk-server/deploy/linux/`) | written, now with `publish-update.sh`; units pass `systemd-analyze verify`; **not run under systemd** (none in this container) |
| Company server (`vd.veesta.net` = `2.144.25.25`) | **not updated**: nothing was changed on it from here (no SSH from the build environment); owner action, see §6c |

## 6. State at the end of session 1 (2026-12-17)

Done since the table above: logical commits in all three repositories
(client 17, server 8, hbb_common 4/5); client unit tests (all pass);
static server build and release archive; server deployment test (40/40);
integration test on the final packages (23/23 at the time); interoperability with the
unmodified upstream client; RPM packages; artifact collection with
checksums; branding audit including binaries and packages (0 unexplained);
documentation and reports; Windows CI workflow.

## 6a. Round 5 (2026-12-18)

Changes, at the owner's requests (details in
`../documentation/CLIENT_CONFIGURATION.md` and `SERVER_CONFIGURATION.md`):
company server `2.144.25.25:21116` (relay `:21117`) and its public key
compiled in as defaults; web pages default to `https://www.veesta.com`;
`<id>@vd` alias for the built-in server; Change ID implemented in
`veestadesk-hbbs`; About pages without the RustDesk licence link and
attribution box; account pages hidden without an API server; new
placeholder icon (`screenshots/icon-preview.png`); Windows workflow job
`build-windows-x86` (32-bit, legacy Sciter UI, bundles `sciter.dll`).
Sources: client 19 commits (`4369e42`), server 10 (`9cae1df`), hbb_common
5/6 (`sources/SOURCES.txt`).

Verified in round 5 (logs in `logs/*-r5.log`): Linux client rebuilt
(`veestadesk-1.5.5.deb` 28,068,218 bytes) and RPMs built; server glibc and
static builds; server tests 28/28 (glibc); client unit tests (hbb_common
branding 5, library 283, scrap 20, clipboard 21, Flutter 203 + 1 skipped);
integration 28/28 (new: Change ID, built-in server); branding audit of
sources 0 unexplained; `cargo check --release --features inline` of the
Sciter code path on Linux (compile check only).

Not verified in round 5: the packaged static server binaries in the server
and integration tests; the deployment test (last 40/40 on 2026-12-17);
interoperability with the upstream client; the company server itself
(nobody has connected to 2.144.25.25). The `client-*.png` screenshots were re-captured with the round-5 build
(10/10 captured; the client was pointed at 127.0.0.1 so it never contacted
the company server).

Windows run 5 (id 50343606548, commit `34f4244`, jobs x64 and x86):

**Run 5 (id 50343606548, commit `34f4244`, 2026-12-18): both jobs succeeded.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,171,904 bytes, `veestadesk-windows-x64.msi` 26,672,883 bytes, `veestadesk-windows-x64-portable.zip`. x86 (legacy Sciter UI, first run of the new job): `veestadesk-windows-x86.exe` 13,650,944 bytes (PE32, Intel 80386) and `veestadesk-windows-x86-portable.zip`, which includes the third-party `sciter.dll`. The workflow's own checks passed on the runner (32-bit PE check, `veestadesk.exe --version` equal to 1.5.5). Checked here afterwards: the default ID server, its public key and `www.veesta.com` are present as strings in `libveestadesk.dll` (x64) and `veestadesk.exe` (x86); branding audit with all artifacts: 0 unexplained. Not installed or run interactively on Windows; unsigned.

## 6b. Round 6 (2026-12-19)

Changes, at the owner's requests of 2026-12-19 (details in
`../documentation/CLIENT_CONFIGURATION.md`, "The built-in server", and
`../documentation/BRANDING_GUIDE.md` §7.1):

- **Built-in server by host name:** `vd.veesta.net:21116` (ID) and
  `vd.veesta.net:21117` (relay), same public key. It is an internal default
  only: never shown in the UI or written to the settings (the ID/Relay
  server dialog opens empty); a server the user enters replaces it.
- The legacy (32-bit Sciter) UI no longer says "For faster connection,
  please set up your own server"; the translation key was removed from all
  languages.
- **Artwork:** the "V cut out of a D" icon was rejected by the owner. Four
  proposals A–D are in `branding/options/` (contact sheet
  `screenshots/icon-options.png`); A (white "VD" monogram on a blue → cyan
  tile) is applied to the masters and all round-6 builds pending the
  owner's choice. Not approved as official artwork at the time (the
  owner chose A in round 7).
- Test tooling: the screenshot script runs the client in an empty network
  namespace (`unshare -n`) with no server entered; the integration test
  pre-configures the host so no test client contacts the built-in server;
  integration step 8 checks for `vd.veesta.net:21116` and the key in the
  installed library.

Sources: client 20 commits (`b6171df`), server 11 (`fc6cb6e`), hbb_common
6 (client branch) / 7 (server branch) (`sources/SOURCES.txt`); this
repository at commit `b5bc490`.

Verified in round 6 (logs in `logs/*-r6.log`): Linux client rebuilt
(exit 0, `veestadesk-1.5.5.deb` 28,069,066 bytes) and two RPMs built (not
installed); server glibc and static (musl) builds, exit 0, static binaries
packaged in `artifacts/server/linux`; server tests 28/28 on the glibc build
and **27/27 on the packaged static binaries** (`--no-cargo`; closes the
round-5 gap for the smoke tests); client unit tests (hbb_common branding 5,
library 283, scrap 20, clipboard 21, Flutter 203 + 1 skipped); integration
28/28 (round-6 `.deb` + glibc server); screenshots 12 captured, 0 failed,
including the new `client-server-dialog-{en,fa}.png`, which show the
ID/Relay server dialog **empty** in a build that has the server compiled in.

Also verified in round 6: Windows CI run 7 (both jobs; see below) and the
branding audit with all round-6 artifacts (PASS, 0 unexplained,
`logs/branding-audit-r6.log`).

Not verified in round 6: the deployment test (last
40/40 on 2026-12-17); interoperability with the upstream client
(2026-12-17); the static server binaries in the integration test (glibc
build used); the legacy Sciter compile check on Linux; anything on Windows
beyond the CI checks; **the real server and DNS** — nobody has tested a
client against `2.144.25.25` or `vd.veesta.net`.

**DNS is in place.** A first check from the build environment on
2026-12-19 returned the domain's wildcard answer (`62.210.16.61`); a later
check the same day returned `2.144.25.25` for `vd.veesta.net`. Only name
resolution was checked, not a connection to the server.

Windows run 6 (id 50375817485, commit `b5bc490`) was **cancelled**: x86
succeeded, but x64 was lost twice to the runner's connection to the release
host that serves the custom Flutter engine archive ("connection refused",
then a stall of more than 17 minutes in the same download step) — a network
problem on the runner, not a build error. None of its files are used. The
workflow was hardened in commit `b0e5263` (curl with retries, connect
timeout and stall limit; 20-minute limit on the engine step).

**Windows run 7 (id 50383101592, commit `b0e5263`; same sources as run 6:
client `b6171df`, server `fc6cb6e`): both jobs succeeded.** Files in
`artifacts/client/windows/`: `veestadesk-windows-x64.exe` 26,214,400 bytes,
`veestadesk-windows-x64.msi` 26,734,323, `veestadesk-windows-x64-portable.zip`
35,628,814, `veestadesk-windows-x86.exe` 13,699,584 (legacy Sciter UI),
`veestadesk-windows-x86-portable.zip` 19,399,636 (includes the third-party
`sciter.dll`). Runner checks passed (32-bit PE check for x86, `--version`
1.5.5 for both). String search here: x64 `libveestadesk.dll` contains
`vd.veesta.net:21116`, `vd.veesta.net:21117`, the public key and
`www.veesta.com`; x86 `veestadesk.exe` contains `vd.veesta.net:21116`, the
key and `www.veesta.com` (the relay default was emitted as inline constants,
not one literal string; the relay address is in any case derived from the
ID server host when the server does not announce one) and no "set up your
own server" text; neither contains `2.144.25.25`. Not installed or run
interactively on Windows; unsigned.

## 6c. Round 7 (2026-12-19) — current state

Changes, after the owner's decisions of 2026-12-19 (details in
`../documentation/`):

- **Version 1.5.6** (upstream base still 1.5.5; `scripts/release/set-version.sh`).
  Clients only update to a higher version, and 1.5.6 is the first release
  that contains the update settings, so installations of 1.5.5 have to be
  upgraded by hand once.
- **Client self-update from the company's own server** (owner's choice; not
  GitHub Releases). The client GETs
  `http://vd.veesta.net:21114/updates/latest.json` (no device information
  sent; upstream POSTed OS, architecture and fingerprint). Every release URL
  must lie exactly under the compiled-in base; the metadata must carry an
  Ed25519 signature that verifies with the compiled-in release key
  (`hbb_common/src/branding.rs`, key id `2026-ed25519-main`); the installer
  must match the signed size and SHA-256 before it is run. Plain HTTP is
  tolerated for that reason (`UpdateReleaseBase` in
  `veestadesk/src/common.rs`). GitHub Releases remain available as a
  build-time shorthand. A sub-agent reviewed every install path and
  reported no path that executes an unverified download; unreachable
  legacy-UI code that would have downloaded without verification was
  removed. Linux has no self-install (notice and download link only).
- **Server:** `veestadesk-hbbs` serves the update files read-only on TCP
  port − 2 (21114) from `<data dir>/updates` (`--updates-dir`, `none`
  disables it); new `deploy/linux/publish-update.sh` (validates a release
  bundle, installs it atomically, `latest.json` last; `--list`, `--remove`,
  `--set-latest`, `--keep-latest`, `--replace`, `--sha256`); `backup.sh`
  leaves `updates/` out by default. No new dependency (axum and tower-http
  were already in `Cargo.toml`; `Cargo.lock` unchanged). The sub-agent's own
  tests: `cargo test` 9 passed (8 new), `publish-update.sh` scenarios 41
  passed, an end-to-end run on test ports 24 of 25 (the one failure: IPv6
  loopback; the container has no IPv6).
- **Release tooling (this repository):** `scripts/release/set-version.sh`,
  `scripts/release/make-update-bundle.sh` (signs with the secret key from the
  environment only, then verifies against the public key compiled into the
  clients), `scripts/release/server-upgrade.sh` (one-step update or
  migration of an existing server; keeps the key pair; refuses if the key
  differs from the one compiled into the clients; rollback),
  `scripts/test/update-e2e-test.sh`, `scripts/test/test-server-upgrade.sh`.
- **Release signing key:** created in this session at the owner's request
  ("Claude creates it"). The public half is compiled in; the secret half
  was handed to the owner in the chat and is **not** stored in the
  repository. The owner must keep it safe and backed up: future releases
  cannot be signed without it.
- **Artwork:** the owner chose proposal A (already applied).

Sources: client 22 commits (`ee012b1`), server 12 (`5680ddc`), hbb_common
8 (client branch) / 9 (server branch) (`sources/SOURCES.txt`); this
repository at commit `6a73e00`.

Verified in round 7 (logs in `logs/*-r7.log`): Linux client rebuilt (exit
0, `veestadesk-1.5.6.deb` 28,075,678 bytes) and two RPMs built (not
installed); server glibc build (exit 0) and static (musl) build (exit 0;
the logged invocation found the target up to date), static binaries
packaged in `artifacts/server/linux`; server tests **32/32** on the glibc
build and **31/31** on the packaged static binaries (`--no-cargo`);
**deployment test 49/49** on the round-7 archive (first run since
2026-12-17; covers publishing and serving update files, path-traversal
refusal and the backup without `updates/`); client unit tests (hbb_common
branding 5, library 298, scrap 20, clipboard 21, Flutter 203 + 1 skipped);
integration **28/28** (1.5.6 `.deb` + glibc server); screenshots 12 passed,
0 failed (10 pictures + 2 window-title checks); **update end-to-end 9/9**;
**server upgrade script 97/97** in the main session's run (no Docker
daemon, so the Docker cases did not run; the sub-agent that wrote the
script reported 119/119 in its own run with a local Docker daemon).

What the update end-to-end test really shows: in a private network
namespace where `vd.veesta.net` points to a local Veesta Desk ID server, a
bundle for **1.5.7** made with `make-update-bundle.sh` (signed with the real
release key; it contains the run-7 1.5.5 Windows installers only as
stand-in files) is accepted by `publish-update.sh` and served on 21114; the
stock 1.5.6 Linux client fetches `latest.json` by GET and shows "There is a
new version of Veesta Desk available (1.5.7)" with a Download button
(`evidence/update/client-offered.png`); with `latest.json` pointing to a
foreign host, or to the running version, no notice is shown.

**Not tested anywhere:** downloading and installing an update (Windows and
macOS only; cannot run on Linux); the Windows builds of this code
(run 8 compiled them; they have not been run); the real server (it has not been updated); reachability
of TCP 21114 on the real server; the upgrade script's systemd and pm2 paths
(the container has neither) and the script on the real server; the
packaged static server binaries in the integration test;
interoperability with the upstream client since 2026-12-17; the legacy
Sciter compile check on Linux since round 5.

**Server update status.** The owner asked for the server to be updated
over SSH. The build environment can only make HTTPS requests through a
proxy (no SSH), so **nothing was changed on the server**. Until the owner
has run `scripts/release/server-upgrade.sh` on it, opened TCP 21114 and
published the 1.5.6 bundle, Change ID does not work against it and no
update files are served.

Windows: CI run 8 (id 50395557617, commit `6a73e00`; version 1.5.6; x64
and x86): **both jobs succeeded on the first attempt**. The files in
`artifacts/client/windows/` are now the run-8 files
(`veestadesk-windows-x64.exe` 26,231,296 bytes, `.msi` 26,738,419,
`-x64-portable.zip` 35,645,237, `veestadesk-windows-x86.exe` 13,729,280
(legacy Sciter UI), `-x86-portable.zip` 19,440,948). The workflow's own
checks passed on the runner (32-bit PE check for x86; `--version` = 1.5.6
for both), so the Windows-only update code compiled; it has not been run.
A string search here found in both x64 `libveestadesk.dll` and x86
`veestadesk.exe`: `vd.veesta.net:21116`, the update base
`vd.veesta.net:21114/updates`, the release public key, the key id
`2026-ed25519-main`, the server public key and `1.5.6`.

The real 1.5.6 update bundle was made from these installers with
`scripts/release/make-update-bundle.sh`:
`artifacts/updates/veestadesk-update-bundle-1.5.6.tar.gz` (65,341,193
bytes, SHA-256
`251538dfb9949309bc722396e9ab5adf810e310096b6989fbc086bf64a400d60`, also in
the `.sha256` file next to it). It holds `latest.json` (pointing to
`http://vd.veesta.net:21114/updates/releases/tag/1.5.6`), the download page,
the signed metadata and its signature, and three installers
(`veestadesk-1.5.6-x86_64.exe`, `veestadesk-1.5.6-x86_64.msi`,
`veestadesk-1.5.6-x86-sciter.exe`; selectors `windows/x86_64/exe`,
`windows/x86_64/msi`, `windows/x86/exe`). The tool verified the signature
against the public key compiled into the clients, and the server's
`publish-update.sh` accepted the bundle (with `--sha256`) in a staging
directory. It has **not** been published on the real server. Branding
audit with all round-7 artifacts: **PASS, 0 unexplained**
(`logs/branding-audit-r7.log`). `artifacts/SHA256SUMS` and
`artifacts/MANIFEST.md` were regenerated and list `artifacts/updates/*` and
`artifacts/server/linux/server-upgrade.sh`. Still not done: nothing was
installed or run on Windows; downloading and installing an update has never
been exercised; the files are unsigned (no Authenticode).

Open (details in `KNOWN_ISSUES.md`; owner actions first):

1. **Owner, on the company server:** run `server-upgrade.sh` (`--dry-run`
   first; back up `id_ed25519`), open TCP 21114, publish the 1.5.6 bundle
   with `publish-update.sh` (`KNOWN_ISSUES.md` items 1-3). Then test a
   stock client against it (connection, Change ID, update notice).
2. **Owner:** keep the release signing key safe and backed up
   (`KNOWN_ISSUES.md` item 4).
3. Upgrade existing 1.5.5 installations to 1.5.6 by hand once.
4. Optional hardening: serve the update tree over HTTPS (`KNOWN_ISSUES.md`
   item 12).
5. Re-run the integration test against the packaged static server
   binaries; repeat the interoperability test.
6. Other owner decisions: legal entity name, source-offer URL
   (`VEESTADESK_SOURCE_URL`, recommended now that the About page has no
   licence notice), `sciter.dll` redistribution terms for the 32-bit build,
   repository hosting.
7. Windows client: installation, use and self-update on Windows are
   untested; unsigned.
8. macOS / Android / iOS builds, code signing.
9. Next upstream server release (unreleased hardening commits after 1.1.16).
10. Combined third-party licence notice.

To start a Windows build from a work branch: change
`.github/windows-build.trigger`, commit and push. Poll with
`gh api repos/htoraby/VeestaDesk/actions/runs`.

## 7. Key design decisions (do not undo without reason)

- **Two names.** `APP_NAME = "VeestaDesk"` is the identifier form (config dir
  `~/.config/veestadesk`, IPC `/tmp/VeestaDesk-<uid>/`, registry, service,
  install dir, exe). `APP_DISPLAY_NAME = "Veesta Desk"` is what people see.
  Rust: `crate::get_app_name()` vs `crate::get_app_display_name()`; Dart:
  `appName` vs `appDisplayName`.
- **Identifiers.** Application id `com.veesta.veestadesk` (bundle id, Android
  package, Linux GTK application id, D-Bus name, Flutter method channels);
  URL scheme `veestadesk://`; core library `libveestadesk.so`
  (crate lib name `libveestadesk`, FRB class `VeestadeskImpl`).
- **No upstream services; company server as internal default.** No upstream
  ID/relay/API/update server or key is compiled in. Since 2026-12-18 the
  company server and its public key are the compiled-in defaults (owner's
  request); since 2026-12-19 it is addressed by host name,
  `vd.veesta.net:21116` / relay `vd.veesta.net:21117` (so a server move
  needs only a DNS change). The default is used **internally** while the
  user's ID-server setting is empty; it is never shown in the UI or written
  to the settings, and a user-entered server replaces it. There is still no
  API server. Since round 7 the update tree is
  `http://vd.veesta.net:21114/updates`, served by `veestadesk-hbbs`.
  Build-time settings (all in `branding.rs`):
  `VEESTADESK_ID_SERVER`, `VEESTADESK_RELAY_SERVER`, `VEESTADESK_API_SERVER`,
  `VEESTADESK_SERVER_PUBLIC_KEY`, `VEESTADESK_UPDATE_BASE_URL`,
  `VEESTADESK_UPDATE_URL`, `VEESTADESK_UPDATE_GITHUB_REPO`, `VEESTADESK_UPDATE_PUBLIC_KEY`,
  `VEESTADESK_UPDATE_KEY_ID`, `VEESTADESK_WEBSITE_URL`, `VEESTADESK_SUPPORT_URL`,
  `VEESTADESK_DOCS_URL`, `VEESTADESK_PRIVACY_URL`, `VEESTADESK_DOWNLOAD_URL`,
  `VEESTADESK_SOURCE_URL` (plus `VEESTADESK_ID_SERVER_2`/`_3`). Web pages
  default to `https://www.veesta.com`. Setting `VEESTADESK_ID_SERVER=""`
  builds a client without a built-in server; such a client stays idle and
  shows "No server configured…". `<id>@vd` addresses a peer through the
  built-in server.
- **Change ID** is implemented in `veestadesk-hbbs` (UUID + last
  registered IP check, format check, rate limit); see
  `../documentation/SERVER_CONFIGURATION.md`.
- **Self-update is signed and fail-closed.** The upstream release key is not
  trusted. Clients trust only metadata signed with the compiled-in Veesta
  Desk release key (`2026-ed25519-main`), release URLs exactly under the
  compiled-in base, and installers matching the signed size and SHA-256;
  an invalid base URL turns updates off instead of weakening the checks.
  Plain HTTP is accepted because integrity comes from the signature. Only a
  higher version is offered. The secret key lives with the owner, never in
  the repository; `make-update-bundle.sh` reads it from the environment.
- **Server upgrades keep the key pair.** `server-upgrade.sh` refuses to
  continue if the server's key differs from the one compiled into the
  clients (unless `--force-key`).
- **Server binaries**: `hbbs` → `veestadesk-hbbs`, `hbbr` → `veestadesk-hbbr`,
  `rustdesk-utils` → `veestadesk-utils`; package `veestadesk-server`. The
  server's daily version check to the upstream API is off unless
  `VEESTADESK_UPDATE_URL` is set.
- **Kept on purpose** (see `scripts/branding/rules.py`, `allowlist.py`): upstream
  GitHub URLs and third-party fork names (`rustdesk-org/*`), wire/protocol
  values (`rustdesk_idd`, `rustdesk_virtual_displays`, `/@rustdesk/` Android
  paths, help-link keys), names fixed by upstream's signed Windows drivers
  (`RustDeskIddDriver`, `RustDeskPrinterDriver`, privacy window class), the
  product name "RustDesk Server Pro", legal attribution, upstream `docs/`,
  and the upstream Docker/Kubernetes files of the server (Docker work is
  deferred by the owner).
- **Protocol untouched**: protobuf definitions, ports 21115-21119, key
  exchange, password handling are unchanged.

## 8. How to resume

```bash
scripts/setup/install-system-deps.sh && scripts/setup/install-rust.sh
scripts/setup/install-flutter.sh && scripts/setup/fetch-sources.sh   # restores the three repos from sources/
scripts/setup/prepare-vcpkg.sh
scripts/build/build-server.sh && scripts/build/build-client-linux.sh
scripts/test/run-server-tests.sh && sudo scripts/test/integration-test.sh
sudo scripts/test/test-server-deploy.sh && sudo scripts/test/test-server-upgrade.sh
sudo scripts/test/update-e2e-test.sh --bundle FILE    # a signed test bundle (see the script header)
scripts/test/branding-audit.py --artifacts artifacts
```

A release: `scripts/release/set-version.sh X.Y.Z` (higher than what clients
run), build, Windows CI run, then `scripts/release/make-update-bundle.sh
--version X.Y.Z` with the secret release key in the environment (never in
a file in this repository), and `publish-update.sh` on the server.
