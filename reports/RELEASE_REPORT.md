# Release Report

## Artifacts

Checksums and sizes: `../artifacts/MANIFEST.md` and `../artifacts/SHA256SUMS`
(`cd artifacts && sha256sum -c SHA256SUMS`).

| Artifact | Produced by | Contents |
| --- | --- | --- |
| `client/linux/veestadesk-1.5.5-linux-x86_64.deb` | `scripts/build/build-client-linux.sh` | Flutter client, `libveestadesk.so`, service unit, desktop entries, icons, licence and NOTICE. Round-5 build of 2026-12-18 (28,068,218 bytes): company server and key compiled in, new placeholder icon |
| `client/linux/veestadesk-1.5.5-linux-x86_64.rpm`, `…-suse.rpm` | `scripts/build/package-client-linux.sh` | same payload as RPM (Fedora-style and SUSE-style); built, not install-tested |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | `scripts/release/package-server.sh` | static `veestadesk-hbbs` (with Change ID), `veestadesk-hbbr`, `veestadesk-utils`; `deploy/` scripts; systemd units; LICENSE, NOTICE, README, BUILD-INFO |
| `server/linux/bin/*` | same | the three static binaries on their own |

The static server binaries were built on 2026-12-18 from the same source as
the glibc build that passed the server tests (28/28) and the integration
test (28/28); the static binaries themselves were not run through those
tests in round 5, and the deployment test (40/40) dates from 2026-12-17.

Windows client (built by `.github/workflows/build-windows.yml` on a `windows-2022` runner; unsigned; compiled and version-checked, not install-tested). The files in `artifacts/client/windows/` are from run 5:

**Run 5 (id 50343606548, commit `34f4244`, 2026-12-18): both jobs succeeded.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,171,904 bytes, `veestadesk-windows-x64.msi` 26,672,883 bytes, `veestadesk-windows-x64-portable.zip`. x86 (legacy Sciter UI, first run of the new job): `veestadesk-windows-x86.exe` 13,650,944 bytes (PE32, Intel 80386) and `veestadesk-windows-x86-portable.zip`, which includes the third-party `sciter.dll`. The workflow's own checks passed on the runner (32-bit PE check, `veestadesk.exe --version` equal to 1.5.5). Checked here afterwards: the default ID server, its public key and `www.veesta.com` are present as strings in `libveestadesk.dll` (x64) and `veestadesk.exe` (x86); branding audit with all artifacts: 0 unexplained. Not installed or run interactively on Windows; unsigned.


| Artifact | Contents |
| --- | --- |
| `client/windows/veestadesk-windows-x64.exe` | self-extracting installer / portable launcher |
| `client/windows/veestadesk-windows-x64.msi` | MSI package (own upgrade code and component GUIDs) |
| `client/windows/veestadesk-windows-x64-portable.zip` | the unpacked application directory |

Planned once run 5 succeeds: `client/windows/veestadesk-windows-x86.exe` and
`veestadesk-windows-x86-portable.zip` (32-bit, legacy Sciter UI, includes the
third-party `sciter.dll`; its redistribution terms must be confirmed by the
owner before distribution).

Not in this release: macOS, Android and iOS clients, the server's Windows
GUI, Docker images, Flatpak/AppImage/pacman packages. None of the artifacts
is signed.

## Installing

```bash
sudo apt install ./veestadesk-1.5.5-linux-x86_64.deb                 # client (Ubuntu 24.04 or newer)
tar -xzf veestadesk-server-1.1.16-linux-x86_64.tar.gz
sudo veestadesk-server-1.1.16-linux-x86_64/deploy/install.sh         # server
sudo /opt/veestadesk-server/deploy/configure.sh --show               # prints the server public key
```

A stock client uses the company server (`2.144.25.25:21116`, relay
`:21117`, its public key compiled in) while Settings → Network is empty. To
use another server, enter its address **and** key in the client (Settings →
Network). Change ID needs a server running today's `veestadesk-hbbs`.
See `documentation/SERVER_INSTALLATION.md` and `CLIENT_CONFIGURATION.md`.

## Source deliverables

| Item | Location |
| --- | --- |
| Client: 19 commits on upstream 1.5.5 (379 files changed) | `sources/veestadesk-client.bundle`, `sources/patches/veestadesk-client/` |
| Server: 10 commits on upstream 1.1.16 (77 files changed) | `sources/veestadesk-server.bundle`, `sources/patches/veestadesk-server/` |
| hbb_common fork: 5 commits (client branch), 6 (server branch) | `sources/hbb_common.bundle`, `sources/patches/hbb_common-*/` |
| Exact heads | `sources/SOURCES.txt` (client `4369e42`, server `9cae1df`) |

`../artifacts/MANIFEST.md` was regenerated after the round-5 commits and names these heads. The Linux packages were built from the working trees that those commits record.

`scripts/setup/fetch-sources.sh` clones the public upstream repositories and
adds the Veesta Desk commits from the bundles; this was verified to reproduce
the same commit hashes. The repositories have no Git host of their own yet.

## Readiness

| Item | Status |
| --- | --- |
| Linux server builds, runs, deploys | done, tested (round-5 glibc build tested; deployment test from 2026-12-17) |
| Linux client builds, runs, connects | done, tested (round 5: integration 28/28) |
| Windows client, round 5 (x64, x86) | built in CI run 5; not installed or tested on Windows; unsigned |
| Branding audit | sources: zero unexplained (2026-12-18); with all artifacts including Windows run 5: zero unexplained (2026-12-18) |
| Licence texts and notices shipped | done for `.deb`, `.rpm`, server archive |
| In-app licence notice | removed from the About page at the owner's request (2026-12-18); see `KNOWN_ISSUES.md` |
| Official artwork | open: new placeholder artwork in use (`reports/screenshots/icon-preview.png`) |
| Production server address and key compiled into the client | done: `2.144.25.25` and its key; not tested against that server; a DNS name is recommended |
| Source offer URL (`VEESTADESK_SOURCE_URL`) | open; now the only in-app pointer to the source, so recommended before release |
| `sciter.dll` redistribution (32-bit build) | open: owner to confirm |
| Code signing (Windows, macOS, Android) | open |
| Combined third-party licence notice | open |
| Hosting of the three repositories | open |
