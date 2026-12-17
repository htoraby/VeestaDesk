# Implementation Plan — Veesta Desk

This is the plan as it was executed, not a forecast. Status values come from
`reports/PROJECT_STATUS.md` (sections 5 and 6, last updated 2026-12-17). Where
the workspace already shows progress beyond that file, it is noted as
"observed" and still counted as open until PROJECT_STATUS records it.

Legend: **done** — finished and verified; **open** — not done yet.

## Phase 1 — Acquire, investigate, baseline

| Step | What was done | Tool / script | Status |
| --- | --- | --- | --- |
| 1.1 Select versions | Newest release tags: client `1.5.5` (`c8fcee54…`), server `1.1.16` (`73523b31…`); unreleased server `master` commits deliberately excluded | `git tag`, `git log` | done |
| 1.2 Acquire sources | Full clones with remote `upstream`, submodules at the pinned hbb_common commits; pins recorded | `scripts/setup/fetch-sources.sh` (restore), `scripts/env.sh` (pins) | done |
| 1.3 Build environment | System packages, Rust 1.75.0 / 1.90.0, Flutter 3.24.5 + 3.22.3, flutter_rust_bridge 1.80.1, vcpkg `9e593bb1…` with CMake 4.3.0 | `scripts/setup/install-system-deps.sh`, `install-rust.sh`, `install-flutter.sh`, `prepare-vcpkg.sh`, `vcpkg-asset-fetch.sh`, `init-submodules.sh` | done |
| 1.4 Source investigation | Inventory, identifiers, endpoints, brand references, classification | `reports/SOURCE_ANALYSIS.md` | done |
| 1.5 Baseline server build | `hbbs`, `hbbr`, `rustdesk-utils` 1.1.16 (about 6 min) | `scripts/build/build-server.sh --baseline` | done |
| 1.6 Baseline client build | `rustdesk-1.5.5.deb`, 28,069,254 bytes | `scripts/build/generate-bridge.sh`, `scripts/build/build-client-linux.sh` on `toolchains/baseline/rustdesk` | done |

Environment note: GitHub archive-tarball downloads are blocked in this
environment while git clones work; `scripts/setup/vcpkg-asset-fetch.sh`
rebuilds the tarballs from a shallow git fetch (vcpkg still verifies the
SHA-512).

## Phase 2 — Branding architecture and source changes

| Step | What was done | Tool / script | Status |
| --- | --- | --- | --- |
| 2.1 Fork hbb_common | `hbb_common/` with branches `veestadesk-client` (3 commits on `4aa4ed2…`, head `e1e9151`) and `veestadesk-server` (4 commits on `83419b6…`, head `2b45e8f`); `src/branding.rs` added; `APP_NAME`/`ORG` defaults, `RENDEZVOUS_SERVERS`, `RS_PUB_KEY`, version-check URL and help links wired to it | hand-written commits | done |
| 2.2 Submodule URL | `.gitmodules` of both projects: `url = ../hbb_common` (relative) | hand edit | done |
| 2.3 Brand rules | Vocabulary, protected patterns (7 categories), identifier-vs-display classification | `scripts/branding/rules.py` | done |
| 2.4 Rule-driven rebranding | Client and server rewritten and files renamed; per-file overrides and exclusions; MSI component GUIDs remapped (21) | `scripts/branding/rebrand.py --project client|server --apply`, `msi-guid-map.json` | done |
| 2.5 Hand-written changes | Two-name API (`get_app_name` / `get_app_display_name`), new FFI (`main_get_app_display_name_sync`, `main_get_product_url`, `main_is_update_check_available`, `main_is_id_server_configured`), no-server behaviour, fail-closed updater, About page attribution, server version check opt-in | see `documentation/UPSTREAM_UPDATE_GUIDE.md` §4.3 for the file list | done |
| 2.6 Artwork | Temporary placeholder masters in `branding/`, 55 client and 16 server generated files | `scripts/branding/generate-assets.py` | done (placeholder art only) |
| 2.7 Server deployment | systemd units (unprivileged user, `UMask=0077`), `deploy/linux/*` management scripts, Debian/FreeBSD packaging renamed | hand-written | done; units pass `systemd-analyze verify`; the deployment scripts passed a 40-check test without systemd (reported by the main session; not re-run here); **not run under systemd** (none in the container) |
| 2.8 Commit as logical commits | PROJECT_STATUS lists this as open. Observed: branch `veestadesk` now carries 9 client commits on 1.5.5 and 5 server commits on 1.1.16; new uncommitted edits exist in the client tree | `git` | **open** (per PROJECT_STATUS) |

## Phase 3 — Builds

| Step | Tool / script | Status |
| --- | --- | --- |
| 3.1 Branded server (glibc) — `veestadesk-hbbs`, `veestadesk-hbbr`, `veestadesk-utils` 1.1.16 | `scripts/build/build-server.sh` | done |
| 3.2 Branded Linux client — `veestadesk-1.5.5.deb`, 28,088,674 bytes | `scripts/build/generate-bridge.sh`, `build-client-linux.sh` | done |
| 3.3 Static (musl) server, release tarball, SHA-256 checksums | `scripts/release/package-server.sh` | **open** (observed: `artifacts/server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` exists; not yet recorded) |
| 3.4 RPM package of the client | `rpmbuild` with `res/rpm-flutter.spec` | reported built by the main session after PROJECT_STATUS was written: `veestadesk-1.5.5-0.x86_64.rpm` (35,166,261 bytes, in `/root/rpmbuild/RPMS/x86_64/`, licence tag `AGPL-3.0-only`); to be recorded in PROJECT_STATUS |
| 3.5 Windows build workflow (GitHub Actions); review of Android/iOS/macOS/Windows changes | — | **open**; these platforms cannot be built here |

## Phase 4 — Tests and audit

| Step | Tool / script | Status |
| --- | --- | --- |
| 4.1 Server smoke test (unit tests, version/help text, key tools, start-up, ports, key files, doctor) | `scripts/test/run-server-tests.sh` | done — **27/27 pass** |
| 4.2 Client↔server integration (registration, direct + relayed session, remote input, wrong password, wrong key, no-server behaviour) | `sudo scripts/test/integration-test.sh` | done — **23/23 pass**; evidence in `reports/evidence/integration/` |
| 4.3 Branding audit of sources | `scripts/test/branding-audit.py` | done — **0 unexplained** |
| 4.4 Client unit tests (`cargo test`, `flutter test`) | — | **open** |
| 4.5 Branding audit including built artifacts; `reports/BRANDING_AUDIT.md` | `scripts/test/branding-audit.py --artifacts artifacts` | **open** |

## Phase 5 — Release and documentation

| Step | Tool / script | Status |
| --- | --- | --- |
| 5.1 Documentation (12 files) and remaining reports | `documentation/`, `reports/` | **open** (in progress: this file, `SOURCE_ANALYSIS.md`, `BRANDING_GUIDE.md`, `UPSTREAM_UPDATE_GUIDE.md`, `LICENSE_COMPLIANCE.md`) |
| 5.2 Final export of the three repositories to `sources/` and push | `scripts/release/export-sources.sh` | **open** — the current `sources/SOURCES.txt` (2026-12-17T22:18Z) still records 0 commits on both `veestadesk` branches plus WIP snapshots |
| 5.3 Copy artifacts to `artifacts/`, checksums | `scripts/release/package-server.sh`, manual | **open** |

## Design decisions and rationale

**Two names.** Upstream used one string, `APP_NAME = "RustDesk"`, both as an
identifier and as display text. Veesta Desk splits it:
`APP_NAME = "VeestaDesk"` names things programs look up (config directory
`~/.config/veestadesk`, IPC `/tmp/VeestaDesk-<uid>/`, registry, Windows
service, install directory, executable) and must not contain a space;
`APP_DISPLAY_NAME = "Veesta Desk"` is what people see. Rust:
`get_app_name()` / `get_app_display_name()`; Dart: `appName` /
`appDisplayName`.

**One definition of identity.** `libs/hbb_common/src/branding.rs` (in the
fork) holds the names, application id `com.veesta.veestadesk`, the server
product names, the upstream attribution constants and every build-time
endpoint. Both client and server read it.

**No upstream service defaults.** No ID, relay, API or update server and no
server key is compiled in. They are supplied at build time
(`VEESTADESK_ID_SERVER`, `VEESTADESK_RELAY_SERVER`, `VEESTADESK_API_SERVER`,
`VEESTADESK_SERVER_PUBLIC_KEY`, `VEESTADESK_UPDATE_URL`, …) or at run time in
Settings. A host name alone is useless without the matching key, and
silently pointing users at the upstream public service, or at a
`veesta.com` host that does not exist, would be wrong either way. With no
server the client stays idle and says "No server configured…" (verified by
the integration test). Product web pages (website, docs, privacy, download,
support) default to the same paths under `veesta.com`.

**Fail-closed self-update.** The upstream release key is no longer trusted;
the signature context and metadata names are Veesta Desk's own, so
upstream-signed metadata can never validate. Trusted keys
(`VEESTADESK_UPDATE_PUBLIC_KEY`, `VEESTADESK_UPDATE_KEY_ID`) and the release
repository (`VEESTADESK_UPDATE_GITHUB_REPO`) are build-time settings; without
them every update path refuses. The server's daily version check to the
upstream API is off unless `VEESTADESK_UPDATE_URL` is set.

**Relative submodule URL and an hbb_common fork.** The product identity has
to live in the shared library, so hbb_common is forked with a minimal,
rebase-friendly diff (three or four commits per branch). `.gitmodules` uses
`../hbb_common`, which resolves to the sibling repository locally and on any
Git host where the three repositories sit side by side.

**Rule-driven, idempotent rebranding instead of one-off edits.** About 6,700
brand occurrences in the client cannot be edited by hand reliably, and a
blind replace breaks dependencies, drivers and the wire protocol
(`SOURCE_ANALYSIS.md` §5.3). `rebrand.py` classifies every occurrence with
`rules.py`, keeps protected references, and is idempotent: a dry run on the
current tree reports 0 files to change, so it can be re-run after every
upstream merge to rebrand new upstream text. `branding-audit.py` proves the
result (zero unexplained references).

**Retained on purpose.** Upstream GitHub URLs and the `rustdesk-org/*`
third-party forks; wire/protocol values (`rustdesk_virtual_displays`,
`/@rustdesk/`, help-link keys); names fixed by upstream's signed Windows
drivers and helper DLL (`RustDeskIddDriver`, `RustDeskPrinterDriver`, privacy
window class); the product name "RustDesk Server Pro"; legal attribution
(copyright, `authors`, licence files, derivative notices); upstream `docs/`;
and the server's upstream Docker/Kubernetes files (container work deferred by
the owner).

**Protocol untouched.** Protobuf definitions, ports 21115–21119, key exchange
and password handling are unchanged.

## Open items (in order, from PROJECT_STATUS §6)

1. Commit the client, server and hbb_common work as logical commits and
   commit any remaining working-tree changes.
2. Run the client unit tests (`cargo test`, `flutter test`) and record results.
3. Static (musl) server build, server release tarball, artifacts and SHA-256 checksums.
4. Branding audit including built artifacts; write `reports/BRANDING_AUDIT.md`.
5. RPM package of the client.
6. Windows build workflow; review of the Android/iOS/macOS/Windows changes.
7. Documentation (12 files) and the remaining reports.
8. Final export of the three repositories to `sources/` and push.

Additional items found while writing the documentation:

- The branding self-test in `hbb_common/src/branding.rs` had been inverted
  by the domain mapping; it is fixed by commits `e1e9151` (client branch) and
  `2b45e8f` (server branch). The superprojects still record the previous
  fork commits (`4f18781`, `6b6557d`) as their `libs/hbb_common` pointer:
  move the pointers and commit. Two doc comments in `branding.rs` still read
  "the upstream `veesta.com` pages" / "Every upstream web property
  (`veesta.com` …)" where `rustdesk.com` was meant.
- `reports/KNOWN_ISSUES.md` is referenced by PROJECT_STATUS but does not exist yet.
- Company decisions still pending: legal entity name (`CompanyName`/MSI
  manufacturer currently "Veesta"), maintainer e-mail (`info@veesta.com`),
  `VEESTADESK_SOURCE_URL`, official artwork (see `documentation/BRANDING_GUIDE.md`).
- Licence packaging gaps listed in `documentation/LICENSE_COMPLIANCE.md`
  (the licence text is not shipped in the client `.deb` or `.rpm`).
