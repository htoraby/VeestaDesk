# Release Report

State after round 6 (2026-12-19). **Not ready for distribution yet**: no
client has been tested against the company server, the server still has to
be updated to the current package (needed for Change ID), the Windows files
are unsigned and untested on Windows, and the artwork is still a proposal.
The DNS record `vd.veesta.net` → `2.144.25.25` is in place (`KNOWN_ISSUES.md`
item 1).

## Artifacts

Checksums and sizes: `../artifacts/MANIFEST.md` and `../artifacts/SHA256SUMS`
(`cd artifacts && sha256sum -c SHA256SUMS`).

| Artifact | Produced by | Contents |
| --- | --- | --- |
| `client/linux/veestadesk-1.5.5-linux-x86_64.deb` | `scripts/build/build-client-linux.sh` | Flutter client, `libveestadesk.so`, service unit, desktop entries, icons, licence and NOTICE. Round-6 build (28,069,066 bytes): built-in server `vd.veesta.net:21116` / `:21117` and its key (internal default, not shown in the UI), artwork proposal A |
| `client/linux/veestadesk-1.5.5-linux-x86_64.rpm`, `…-suse.rpm` | `scripts/build/package-client-linux.sh` | same payload as RPM (Fedora-style and SUSE-style), round 6; built, not install-tested |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | `scripts/release/package-server.sh` | static `veestadesk-hbbs` (with Change ID), `veestadesk-hbbr`, `veestadesk-utils`; `deploy/` scripts; systemd units; LICENSE, NOTICE, README, BUILD-INFO |
| `server/linux/bin/*` | same | the three static binaries on their own |

The static server binaries were rebuilt in round 6. The packaged binaries
themselves passed the server smoke tests (27/27, `--no-cargo`); the glibc
build of the same source passed the server tests (28/28) and the integration
test (28/28). The integration test did not use the static binaries, and the
deployment test (40/40) dates from 2026-12-17.

Windows client (built by `.github/workflows/build-windows.yml` on a
`windows-2022` runner; unsigned; compiled and version-checked, not
install-tested). The files currently in `artifacts/client/windows/` are
from **run 7** (run 6 was cancelled because of runner network failures),
built from the round-6 sources with the host-name default.

**Run 7 (id 50383101592, commit `b0e5263`; client `b6171df`, server `fc6cb6e`, the same sources as the cancelled run 6): both jobs succeeded.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,214,400 bytes, `veestadesk-windows-x64.msi` 26,734,323 bytes, `veestadesk-windows-x64-portable.zip` 35,628,814 bytes. x86 (legacy Sciter UI): `veestadesk-windows-x86.exe` 13,699,584 bytes and `veestadesk-windows-x86-portable.zip` 19,399,636 bytes, which includes the third-party `sciter.dll`. The workflow's own checks passed on the runner (32-bit PE check for x86, `veestadesk.exe --version` equal to 1.5.5 for both). Checked here afterwards by string search: `libveestadesk.dll` (x64) contains `vd.veesta.net:21116`, `vd.veesta.net:21117`, the public key and `www.veesta.com`; `veestadesk.exe` (x86) contains `vd.veesta.net:21116`, the key and `www.veesta.com` and no "set up your own server" text (its relay default was emitted as inline constants rather than one literal string; the relay address is in any case derived from the ID server host when the server does not announce one); neither contains `2.144.25.25`. Branding audit with all round-6 artifacts: 0 unexplained. Not installed or run interactively on Windows; unsigned. Run 6 (id 50375817485, commit `b5bc490`) was cancelled after its x64 job was lost twice to the runner's connection to the host serving the custom Flutter engine archive (a network problem, not a build error); none of its files are used, and the workflow's downloads were hardened in `b0e5263`.

**Run 5 (id 50343606548, commit `34f4244`, 2026-12-18): both jobs succeeded.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,171,904 bytes, `veestadesk-windows-x64.msi` 26,672,883 bytes, `veestadesk-windows-x64-portable.zip`. x86 (legacy Sciter UI, first run of the new job): `veestadesk-windows-x86.exe` 13,650,944 bytes (PE32, Intel 80386) and `veestadesk-windows-x86-portable.zip`, which includes the third-party `sciter.dll`. The workflow's own checks passed on the runner (32-bit PE check, `veestadesk.exe --version` equal to 1.5.5). Checked here afterwards: the default ID server (then `2.144.25.25:21116`), its public key and `www.veesta.com` are present as strings in `libveestadesk.dll` (x64) and `veestadesk.exe` (x86); branding audit with all artifacts: 0 unexplained. Not installed or run interactively on Windows; unsigned.

| Artifact | Contents |
| --- | --- |
| `client/windows/veestadesk-windows-x64.exe` | self-extracting installer / portable launcher |
| `client/windows/veestadesk-windows-x64.msi` | MSI package (own upgrade code and component GUIDs) |
| `client/windows/veestadesk-windows-x64-portable.zip` | the unpacked application directory |
| `client/windows/veestadesk-windows-x86.exe` | 32-bit, legacy Sciter UI |
| `client/windows/veestadesk-windows-x86-portable.zip` | 32-bit application directory, includes the third-party `sciter.dll` (redistribution terms to be confirmed by the owner) |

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

A stock round-6 client uses the built-in server (`vd.veesta.net:21116`,
relay `:21117`, its public key compiled in) **internally** while the user's
ID-server setting is empty; Settings → Network → ID/Relay server stays empty
and nothing is written to the settings. This works only once
`vd.veesta.net` resolves to `2.144.25.25`. To use another server, enter its
address **and** its key in the client (an empty Key falls back to the
built-in key, which does not match another server). Change ID needs a
server running the current `veestadesk-hbbs`. See
`documentation/SERVER_INSTALLATION.md` and `CLIENT_CONFIGURATION.md`.

## Source deliverables

| Item | Location |
| --- | --- |
| Client: 20 commits on upstream 1.5.5 (379 files changed) | `sources/veestadesk-client.bundle`, `sources/patches/veestadesk-client/` |
| Server: 11 commits on upstream 1.1.16 (77 files changed) | `sources/veestadesk-server.bundle`, `sources/patches/veestadesk-server/` |
| hbb_common fork: 6 commits (client branch), 7 (server branch) | `sources/hbb_common.bundle`, `sources/patches/hbb_common-*/` |
| Exact heads | `sources/SOURCES.txt` (client `b6171df`, server `fc6cb6e`) |

`../artifacts/MANIFEST.md` was regenerated after the round-6 commits and names these heads. The Linux packages were built from the working trees that those commits record.

`scripts/setup/fetch-sources.sh` clones the public upstream repositories and
adds the Veesta Desk commits from the bundles; this was verified to reproduce
the same commit hashes. The repositories have no Git host of their own yet.

## Readiness

| Item | Status |
| --- | --- |
| Linux server builds, runs, deploys | done, tested (round 6: glibc build 28/28, packaged static binaries 27/27 smoke tests; deployment test from 2026-12-17) |
| Linux client builds, runs, connects | done, tested against an isolated test server (round 6: integration 28/28) |
| Windows client, round 6 (x64, x86) | built in CI run 7 (run 6 was cancelled because of runner network failures); files in `artifacts/client/windows/`. Not installed or tested on Windows; unsigned |
| Branding audit | round 6: PASS, zero unexplained (sources and all round-6 artifacts, incl. Windows run 7; `logs/branding-audit-r6.log`) |
| Licence texts and notices shipped | done for `.deb`, `.rpm`, server archive |
| In-app licence notice | removed from the About page at the owner's request (2026-12-18); see `KNOWN_ISSUES.md` |
| Official artwork | open: proposal A applied pending the owner's choice among A–D (`reports/screenshots/icon-options.png`) |
| Production server compiled into the client | done in code: `vd.veesta.net` (ID `:21116`, relay `:21117`) and its key, internal default. DNS: `vd.veesta.net` resolves to `2.144.25.25` (checked 2026-12-19 after the owner created the record). Never tested against the real server |
| Source offer URL (`VEESTADESK_SOURCE_URL`) | open; now the only in-app pointer to the source, so recommended before release |
| `sciter.dll` redistribution (32-bit build) | open: owner to confirm |
| Code signing (Windows, macOS, Android) | open |
| Combined third-party licence notice | open |
| Hosting of the three repositories | open |
