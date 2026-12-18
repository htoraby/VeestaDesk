# Veesta Desk documentation

Veesta Desk is a remote desktop product made of two parts:

- **Veesta Desk** (`veestadesk`) — the client application (Flutter user
  interface on a Rust core). It is both the program you control other
  machines with and the agent that makes a machine controllable.
- **Veesta Desk Server** (`veestadesk-server`) — the self-hosted server that
  clients register with: `veestadesk-hbbs` (ID/rendezvous server),
  `veestadesk-hbbr` (relay server) and `veestadesk-utils` (key and
  diagnostics tool).

Veesta Desk is a rebranded derivative of the open-source RustDesk project:
the client is based on RustDesk 1.5.5 and the server on RustDesk Server
1.1.16, both under the GNU AGPL v3.0. The network protocol, encryption, key
exchange, password handling and ports (21115-21119) are unchanged from
upstream. What changed is the identity (names, identifiers, artwork, web
pages under `www.veesta.com`) and the defaults: the **company's own server**
(ID server `vd.veesta.net:21116`, relay `vd.veesta.net:21117` and its public
key) is compiled into the client and used internally whenever the user has
not entered a server (it is never filled into Settings), no upstream server is ever
used, and there is **no API server**. Since 2026-12-19 (client 1.5.6) clients
**update themselves from the company server**: `veestadesk-hbbs` serves signed
release files on TCP 21114 and installed Windows clients download, verify and
install new versions ([SELF_UPDATE.md](SELF_UPDATE.md)). The server also
supports **Change ID**, which upstream's open-source server does not.

## Documents

| Document | What it covers |
| --- | --- |
| [BUILD_LINUX.md](BUILD_LINUX.md) | Building the Linux x86-64 client and its `.deb` on Ubuntu 24.04 with the workspace scripts |
| [BUILD_WINDOWS.md](BUILD_WINDOWS.md) | Building the Windows client (x64 Flutter; 32-bit Sciter build in progress) |
| [BUILD_SERVER.md](BUILD_SERVER.md) | Building the server (glibc and static musl), running its tests |
| [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md) | Installing the server on a systemd Linux host, layout, ports, clients behind a restrictive firewall, backup, update, upgrading or migrating an existing server in one step (`server-upgrade.sh`), uninstall, running without systemd |
| [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md) | `veestadesk-server.conf`, command-line options, environment variables, the key pair, relay settings, Change ID, `veestadesk-utils` |
| [CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md) | The built-in server, pointing clients at another server (UI, command line, build-time `VEESTADESK_*` variables), changing the ID, account pages, file locations, URL scheme, how clients learn about updates (summary) |
| [SELF_UPDATE.md](SELF_UPDATE.md) | Client self-update from the company server: how it works, the release key, the release checklist (`set-version.sh`, `make-update-bundle.sh`, `publish-update.sh`), server requirements, security, troubleshooting |
| [DOCKER_DEPLOYMENT.md](DOCKER_DEPLOYMENT.md) | Status of container deployment (deferred) and what it would take |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Problems met during the work and their fixes, plus common operational problems |
| [BRANDING_GUIDE.md](BRANDING_GUIDE.md) | How the rebranding is done (rules, artwork, audit) |
| [UPSTREAM_UPDATE_GUIDE.md](UPSTREAM_UPDATE_GUIDE.md) | Moving to a newer upstream release |
| [LICENSE_COMPLIANCE.md](LICENSE_COMPLIANCE.md) | AGPL-3.0 obligations, attribution, source availability |

Reports (in [`../reports/`](../reports/)):

- [PROJECT_STATUS.md](../reports/PROJECT_STATUS.md) — authoritative status:
  versions, design decisions, what was built and tested, what is still open.
- [TEST_REPORT.md](../reports/TEST_REPORT.md) — test results.
- [evidence/integration/](../reports/evidence/integration/) — logs and
  screenshots of the client↔server integration test;
  [results.txt](../reports/evidence/integration/results.txt) lists its
  checks.
- [logs/](../reports/logs/) — server smoke-test logs.

## Repositories

The workspace repository (this one) holds the scripts, documentation,
reports and artwork. The source code lives in three separate Git
repositories next to it; they are **not** tracked by the workspace:

| Directory | What it is | Branch | Based on |
| --- | --- | --- | --- |
| `veestadesk/` | Client | `veestadesk` | upstream `rustdesk` tag `1.5.5` (`c8fcee54…`) |
| `veestadesk-server/` | Server | `veestadesk` | upstream `rustdesk-server` tag `1.1.16` (`73523b31…`) |
| `hbb_common/` | Fork of the shared library used by both, as the submodule `libs/hbb_common` | `veestadesk-client`, `veestadesk-server` | upstream `hbb_common` at the commits each project pinned |

Each source repository keeps the upstream project as the remote `upstream`.
The submodule URL is the relative `../hbb_common`, so it resolves to the
sibling repository both locally and on a Git host where the three
repositories sit side by side.

`sources/` in the workspace holds incremental Git bundles and patch series of
the three repositories. `scripts/setup/fetch-sources.sh` restores the
repositories from them (it clones the public upstream and applies the Veesta
Desk commits); `scripts/release/export-sources.sh` writes them.

Other workspace directories:

```
scripts/env.sh           pinned upstream revisions and tool versions (read by every script)
scripts/setup/           system packages, Rust, Flutter, vcpkg, sources, submodules
scripts/build/           build-server.sh, generate-bridge.sh, build-client-linux.sh
scripts/test/            run-server-tests.sh, integration-test.sh, branding-audit.py, update-e2e-test.sh, test-server-upgrade.sh
scripts/release/         export-sources.sh, set-version.sh, make-update-bundle.sh, server-upgrade.sh
scripts/branding/        rebrand.py, rules.py, allowlist.py, generate-assets.py
branding/                artwork masters used by generate-assets.py (proposal A, chosen by the owner on 2026-12-19; B–D in branding/options; see BRANDING_GUIDE.md section 7)
toolchains/              Flutter SDKs, vcpkg, private CMake, cargo target dir (not tracked)
artifacts/               release binaries and packages; artifacts/updates/ holds signed self-update bundles
```

## Where to start

- **Run a server**: [BUILD_SERVER.md](BUILD_SERVER.md) →
  [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md) →
  [SERVER_CONFIGURATION.md](SERVER_CONFIGURATION.md). Note the server's public
  key (`id_ed25519.pub`); every client needs it. For the company server
  (the machine at `2.144.25.25`, reached by clients as `vd.veesta.net`) the
  key is already compiled into the clients, so its private key must be kept
  and backed up. **The DNS A record `vd.veesta.net` → `2.144.25.25` must
  exist** or stock clients cannot reach it; as of 2026-12-19 it did not
  (see [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md)).
- **Connect clients to it**: stock clients use the company server without
  configuration; for any other server see
  [CLIENT_CONFIGURATION.md](CLIENT_CONFIGURATION.md).
- **Upgrade the company server / publish a client update**:
  [SERVER_INSTALLATION.md](SERVER_INSTALLATION.md#updating-or-migrating-an-existing-server-in-one-step),
  then [SELF_UPDATE.md](SELF_UPDATE.md#4-publishing-a-release--checklist).
  The build environment cannot reach the server over SSH, so these steps are
  run by the owner on the server.
- **Build the client**: [BUILD_LINUX.md](BUILD_LINUX.md) (or
  [BUILD_WINDOWS.md](BUILD_WINDOWS.md)). To ship clients for a different
  server, set `VEESTADESK_ID_SERVER` and `VEESTADESK_SERVER_PUBLIC_KEY` at
  build time.
- **Something does not work**: [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

The short version of a full rebuild on a fresh Ubuntu 24.04 x86-64 machine,
from the workspace root:

```bash
scripts/setup/install-system-deps.sh && scripts/setup/install-rust.sh
scripts/setup/install-flutter.sh && scripts/setup/fetch-sources.sh
scripts/setup/prepare-vcpkg.sh
scripts/build/build-server.sh && scripts/build/build-client-linux.sh
scripts/test/run-server-tests.sh && sudo scripts/test/integration-test.sh
```

## What has been verified

Linux x86-64 is built and tested in this workspace (on Ubuntu 24.04); the
Windows x64 client is built on GitHub Actions. Results, including those for
the changes of 2026-12-18 (built-in server, Change ID, About page, account
pages, the since rejected placeholder icon) and 2026-12-19 (built-in server
by name, no "set up your own server" text, self-update, server upgrade
script): see [TEST_REPORT.md](../reports/TEST_REPORT.md),
[BUILD_REPORT.md](../reports/BUILD_REPORT.md) and
[PROJECT_STATUS.md](../reports/PROJECT_STATUS.md). The server systemd units
pass `systemd-analyze verify` but were **not run under systemd** (the build
container has no systemd).

Not built or tested here: macOS, Android and iOS clients; the Windows
client on a real Windows machine; the 32-bit Windows (Sciter) build
(workflow added; result pending — see `reports/BUILD_REPORT.md`); the
client RPM; the server `.deb` packages in `veestadesk-server/debian/`;
anything that needs a running systemd; container images; downloading and
installing a self-update on Windows.
