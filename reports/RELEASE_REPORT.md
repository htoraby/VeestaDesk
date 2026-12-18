# Release Report

State after round 7 (2026-12-19), product version **1.5.6**. **Not ready
for distribution yet**: the company server has **not** been updated (nothing
was changed on it; the owner has to run `scripts/release/server-upgrade.sh`
there, open TCP 21114 and publish the 1.5.6 update bundle — until then
Change ID does not work and no update files are served); no client has been
tested against the company server; the 1.5.6 Windows build (CI run 8) and
the 1.5.6 update bundle are ready but the bundle is not published on the
server, and downloading and installing an update has never been exercised;
the Windows files are unsigned and untested on Windows. The DNS record `vd.veesta.net` → `2.144.25.25` is in
place. Artwork: proposal A, chosen by the owner (`KNOWN_ISSUES.md`).

**Round-7 Windows build and update bundle.** Windows CI run 8 (id
50395557617, commit `6a73e00`, version 1.5.6): both jobs succeeded on the
first attempt; the workflow's own checks passed on the runner (32-bit PE
check for x86; `veestadesk.exe --version` = 1.5.6 for both), so the
Windows-only update code compiled; it has not been run. The update bundle
`updates/veestadesk-update-bundle-1.5.6.tar.gz` (65,341,193 bytes, SHA-256
`251538dfb9949309bc722396e9ab5adf810e310096b6989fbc086bf64a400d60`, also in
the `.sha256` file next to it) was made from these installers; its
signature was verified against the public key compiled into the clients and
the server's `publish-update.sh` accepted it (with `--sha256`) in a staging
directory. It has **not** been published on the real server, which serves
no update files yet; TCP 21114 there has not been checked. Branding audit
with all round-7 artifacts: PASS, 0 unexplained
(`logs/branding-audit-r7.log`).

## Artifacts

Checksums and sizes: `../artifacts/MANIFEST.md` and `../artifacts/SHA256SUMS`
(`cd artifacts && sha256sum -c SHA256SUMS`).

| Artifact | Produced by | Contents |
| --- | --- | --- |
| `client/linux/veestadesk-1.5.6-linux-x86_64.deb` | `scripts/build/build-client-linux.sh` | Flutter client, `libveestadesk.so`, service unit, desktop entries, icons, licence and NOTICE. Round-7 build (28,075,678 bytes): built-in server `vd.veesta.net:21116` / `:21117` and its key (internal default, not shown in the UI), update check against `http://vd.veesta.net:21114/updates` with the compiled-in release key (Linux: notice and download link only, no self-install), artwork proposal A |
| `client/linux/veestadesk-1.5.6-linux-x86_64.rpm`, `…-suse.rpm` | `scripts/build/package-client-linux.sh` | same payload as RPM (Fedora-style and SUSE-style), round 7; built, not install-tested |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | `scripts/release/package-server.sh` | static `veestadesk-hbbs` (with Change ID and the update file service on TCP 21114), `veestadesk-hbbr`, `veestadesk-utils`; `deploy/` scripts (now with `publish-update.sh`); systemd units; LICENSE, NOTICE, README, BUILD-INFO. Round 7, 4,870,897 bytes |
| `server/linux/bin/*` | same | the three static binaries on their own |
| `server/linux/server-upgrade.sh` | copy of `scripts/release/server-upgrade.sh` | one-step update of an existing Veesta Desk Server, or migration of a running upstream-style server, on the target machine; keeps the server's key pair, refuses if that key differs from the one compiled into the clients (unless forced), rolls back on failure |
| `updates/veestadesk-update-bundle-1.5.6.tar.gz` | `scripts/release/make-update-bundle.sh` | signed update bundle for 1.5.6 (65,341,193 bytes; SHA-256 in `updates/veestadesk-update-bundle-1.5.6.tar.gz.sha256`), made from the run-8 Windows installers, to be published on the server with `publish-update.sh`: contains `latest.json` (→ `http://vd.veesta.net:21114/updates/releases/tag/1.5.6`), the download page, the signed metadata and its signature, and `veestadesk-1.5.6-x86_64.exe`, `veestadesk-1.5.6-x86_64.msi`, `veestadesk-1.5.6-x86-sciter.exe` (selectors `windows/x86_64/exe`, `windows/x86_64/msi`, `windows/x86/exe`). Signature verified; accepted by `publish-update.sh` in a staging directory; **not published** on the real server |

The static server binaries were rebuilt in round 7. The packaged binaries
themselves passed the server smoke tests (31/31, `--no-cargo`) and, inside
the archive, the deployment test (49/49, re-run for the first time since
2026-12-17; now covers the update file service); the glibc build of the
same source passed the server tests (32/32) and the integration test
(28/28). The integration test did not use the static binaries. The upgrade
script passed its test harness (97/97 in the main session's run without a
Docker daemon; 119/119 reported by the sub-agent that wrote it, with
Docker); its systemd and pm2 paths have never been executed.

Windows client (built by `.github/workflows/build-windows.yml` on a
`windows-2022` runner; unsigned; compiled and version-checked, not
install-tested). The files currently in `artifacts/client/windows/` are
from **run 8** (id 50395557617, commit `6a73e00`): round-7 sources,
**version 1.5.6, with the update settings**.

**Run 8 (id 50395557617, commit `6a73e00`, version 1.5.6): both jobs succeeded on the first attempt.** x64 (Flutter): `veestadesk-windows-x64.exe` 26,231,296 bytes, `veestadesk-windows-x64.msi` 26,738,419 bytes, `veestadesk-windows-x64-portable.zip` 35,645,237 bytes. x86 (legacy Sciter UI): `veestadesk-windows-x86.exe` 13,729,280 bytes and `veestadesk-windows-x86-portable.zip` 19,440,948 bytes. The workflow's own checks passed on the runner (32-bit PE check for x86, `veestadesk.exe --version` equal to 1.5.6 for both), so the Windows-only update code compiled; it has not been run. Checked here afterwards by string search: x64 `libveestadesk.dll` and x86 `veestadesk.exe` both contain `vd.veesta.net:21116`, the update base `vd.veesta.net:21114/updates`, the release public key, the key id `2026-ed25519-main`, the server public key and `1.5.6`. Branding audit with all round-7 artifacts: PASS, 0 unexplained (`logs/branding-audit-r7.log`). Not installed or run on Windows; unsigned (no Authenticode).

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
sudo apt install ./veestadesk-1.5.6-linux-x86_64.deb                 # client (Ubuntu 24.04 or newer)
tar -xzf veestadesk-server-1.1.16-linux-x86_64.tar.gz
sudo veestadesk-server-1.1.16-linux-x86_64/deploy/install.sh         # new server
sudo /opt/veestadesk-server/deploy/configure.sh --show               # prints the server public key
```

**Existing company server** (keeps its key pair and peer database; run on
the server, with the archive next to the script; `--dry-run` first):

```bash
sudo bash server-upgrade.sh --dry-run
sudo bash server-upgrade.sh
# then open TCP 21114 in the firewall (the script does not touch firewalls) and publish:
sudo /opt/veestadesk-server/deploy/publish-update.sh veestadesk-update-bundle-1.5.6.tar.gz
```

The 1.5.6 bundle is in `artifacts/updates/` (made from the run-8
installers; not yet published on the server). Releases are made with
`scripts/release/set-version.sh` (a higher version than the clients run),
the Windows CI build and `scripts/release/make-update-bundle.sh`, which
signs with the secret release key taken from the environment only and
verifies the result against the public key compiled into the clients.
Installations of 1.5.5 have to be upgraded to 1.5.6 by hand once (1.5.5 has
no update settings). Details: `documentation/`.

A stock round-7 client uses the built-in server (`vd.veesta.net:21116`,
relay `:21117`, its public key compiled in) **internally** while the user's
ID-server setting is empty; Settings → Network → ID/Relay server stays empty
and nothing is written to the settings (`vd.veesta.net` resolves to
`2.144.25.25`). It checks for updates at
`http://vd.veesta.net:21114/updates/latest.json`; until the company server
is upgraded and a bundle is published, that check finds nothing and no
notice is shown. To use another server, enter its address **and** its key
in the client (an empty Key falls back to the built-in key, which does not
match another server). Change ID needs a server running the current
`veestadesk-hbbs`. See
`documentation/SERVER_INSTALLATION.md` and `CLIENT_CONFIGURATION.md`.

## Source deliverables

| Item | Location |
| --- | --- |
| Client: 22 commits on upstream 1.5.5 | `sources/veestadesk-client.bundle`, `sources/patches/veestadesk-client/` |
| Server: 12 commits on upstream 1.1.16 | `sources/veestadesk-server.bundle`, `sources/patches/veestadesk-server/` |
| hbb_common fork: 8 commits (client branch), 9 (server branch) | `sources/hbb_common.bundle`, `sources/patches/hbb_common-*/` |
| Exact heads | `sources/SOURCES.txt` (client `ee012b1`, server `5680ddc`) |

`../artifacts/MANIFEST.md` names these heads (round 7). The Linux packages were built from the working trees that those commits record.

`scripts/setup/fetch-sources.sh` clones the public upstream repositories and
adds the Veesta Desk commits from the bundles; this was verified to reproduce
the same commit hashes. The repositories have no Git host of their own yet.

## Readiness

| Item | Status |
| --- | --- |
| Linux server builds, runs, deploys | done, tested (round 7: glibc build 32/32, packaged static binaries 31/31 smoke tests, deployment test 49/49 on the round-7 archive) |
| Linux client builds, runs, connects | done, tested against an isolated test server (round 7: integration 28/28, 1.5.6) |
| Client self-update | done in code; update notice tested end to end on Linux (round 7, 9/9, in a private network namespace with a stand-in 1.5.7 release). Download and installation (Windows/macOS) not tested anywhere |
| Company server updated (Change ID, update files on TCP 21114) | **open, owner action**: nothing was changed on the server from here (no SSH from the build environment); run `server-upgrade.sh`, open TCP 21114, publish the bundle |
| Update bundle 1.5.6 | made from the run-8 installers, signature verified, accepted by `publish-update.sh` in a staging directory; **not published** on the real server; download and installation never exercised |
| Release signing key | created in this session at the owner's request; public half compiled in (key id `2026-ed25519-main`); the secret half was handed to the owner and is not in the repository. **Owner must keep it safe and backed up** |
| Windows client 1.5.6 (x64, x86) | built by CI run 8 (both jobs succeeded; runner checks passed); files in `artifacts/client/windows/`. Not installed or tested on Windows; unsigned |
| Branding audit | round 6: PASS, zero unexplained (`logs/branding-audit-r6.log`); round 7: PASS, zero unexplained with all round-7 artifacts (`logs/branding-audit-r7.log`) |
| Licence texts and notices shipped | done for `.deb`, `.rpm`, server archive |
| In-app licence notice | removed from the About page at the owner's request (2026-12-18); see `KNOWN_ISSUES.md` |
| Official artwork | done: the owner chose proposal A (2026-12-19), already applied |
| Production server compiled into the client | done in code: `vd.veesta.net` (ID `:21116`, relay `:21117`, updates `:21114`) and its key, internal default. DNS: `vd.veesta.net` resolves to `2.144.25.25` (checked 2026-12-19 after the owner created the record). Never tested against the real server |
| Source offer URL (`VEESTADESK_SOURCE_URL`) | open; now the only in-app pointer to the source, so recommended before release |
| `sciter.dll` redistribution (32-bit build) | open: owner to confirm |
| Code signing (Windows, macOS, Android) | open |
| Combined third-party licence notice | open |
| Hosting of the three repositories | open |
