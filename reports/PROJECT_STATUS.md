# Project Status — Veesta Desk

_Last updated: 2026-12-17 (end of session 1). This file is the hand-over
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
  branding/                    artwork masters (temporary placeholders) + asset manifest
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
| Branded client build | **OK** — `veestadesk-1.5.5.deb` 28,088,674 bytes |
| Server smoke test (`scripts/test/run-server-tests.sh`) | **27/27 pass** |
| Client↔server integration test (`scripts/test/integration-test.sh`) | **23/23 pass** |
| Branding audit of sources (`scripts/test/branding-audit.py`) | **0 unexplained** |
| Server systemd units + management scripts (`veestadesk-server/deploy/linux/`) | written; units pass `systemd-analyze verify`; **not run under systemd** (none in this container) |

## 6. State at the end of session 1 (2026-12-17)

Done since the table above: logical commits in all three repositories
(client 17, server 8, hbb_common 4/5); client unit tests (all pass);
static server build and release archive; server deployment test (40/40);
integration test on the final packages (23/23); interoperability with the
unmodified upstream client; RPM packages; artifact collection with
checksums; branding audit including binaries and packages (0 unexplained);
documentation and reports; Windows CI workflow.

Open (details in `KNOWN_ISSUES.md`):

1. Windows client: **built** by the GitHub Actions workflow (run 4, 2026-12-18): `.exe`, `.msi`, portable zip in `artifacts/client/windows/`. Compiled and version-checked only; installation and use on Windows are untested; unsigned.
2. macOS / Android / iOS builds, code signing.
3. Owner decisions: server address + public key for production builds,
   official artwork, legal entity name, source-offer URL, repository hosting.
4. Next upstream server release (unreleased hardening commits after 1.1.16).
5. Combined third-party licence notice.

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
- **No upstream services.** No ID/relay/API/update server and no server key is
  compiled in. Build-time settings (all in `branding.rs`):
  `VEESTADESK_ID_SERVER`, `VEESTADESK_RELAY_SERVER`, `VEESTADESK_API_SERVER`,
  `VEESTADESK_SERVER_PUBLIC_KEY`, `VEESTADESK_UPDATE_URL`,
  `VEESTADESK_UPDATE_GITHUB_REPO`, `VEESTADESK_UPDATE_PUBLIC_KEY`,
  `VEESTADESK_UPDATE_KEY_ID`, `VEESTADESK_WEBSITE_URL`, `VEESTADESK_SUPPORT_URL`,
  `VEESTADESK_DOCS_URL`, `VEESTADESK_PRIVACY_URL`, `VEESTADESK_DOWNLOAD_URL`,
  `VEESTADESK_SOURCE_URL`. Web pages default to `veesta.com`; service
  endpoints have no default (a server is only usable with its public key).
  With no server configured the client stays idle and shows
  "No server configured…".
- **Self-update is fail-closed.** The upstream release key is not trusted and
  there is no release repository unless supplied at build time.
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
scripts/test/branding-audit.py --artifacts artifacts
```
