# Release Report

## Artifacts

Checksums and sizes: `../artifacts/MANIFEST.md` and `../artifacts/SHA256SUMS`
(`cd artifacts && sha256sum -c SHA256SUMS`).

| Artifact | Produced by | Contents |
| --- | --- | --- |
| `client/linux/veestadesk-1.5.5-linux-x86_64.deb` | `scripts/build/build-client-linux.sh` | Flutter client, `libveestadesk.so`, service unit, desktop entries, icons, licence and NOTICE |
| `client/linux/veestadesk-1.5.5-linux-x86_64.rpm`, `…-suse.rpm` | `scripts/build/package-client-linux.sh` | same payload as RPM (Fedora-style and SUSE-style); built, not install-tested |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | `scripts/release/package-server.sh` | static `veestadesk-hbbs`, `veestadesk-hbbr`, `veestadesk-utils`; `deploy/` scripts; systemd units; LICENSE, NOTICE, README, BUILD-INFO |
| `server/linux/bin/*` | same | the three static binaries on their own |

Windows client (built by `.github/workflows/build-windows.yml`, run 4, on a `windows-2022` runner; unsigned; compiled and version-checked, not install-tested):

| Artifact | Contents |
| --- | --- |
| `client/windows/veestadesk-windows-x64.exe` | self-extracting installer / portable launcher |
| `client/windows/veestadesk-windows-x64.msi` | MSI package (own upgrade code and component GUIDs) |
| `client/windows/veestadesk-windows-x64-portable.zip` | the unpacked application directory |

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

Then enter the server address and key in the client (Settings → Network).
See `documentation/SERVER_INSTALLATION.md` and `CLIENT_CONFIGURATION.md`.

## Source deliverables

| Item | Location |
| --- | --- |
| Client: 17 commits on upstream 1.5.5 (about 380 files changed) | `sources/veestadesk-client.bundle`, `sources/patches/veestadesk-client/` |
| Server: 8 commits on upstream 1.1.16 (74 files changed) | `sources/veestadesk-server.bundle`, `sources/patches/veestadesk-server/` |
| hbb_common fork: 4 commits (client branch), 5 (server branch) | `sources/hbb_common.bundle`, `sources/patches/hbb_common-*/` |
| Exact heads | `sources/SOURCES.txt` |

`scripts/setup/fetch-sources.sh` clones the public upstream repositories and
adds the Veesta Desk commits from the bundles; this was verified to reproduce
the same commit hashes. The repositories have no Git host of their own yet.

## Readiness

| Item | Status |
| --- | --- |
| Linux server builds, runs, deploys | done, tested |
| Linux client builds, runs, connects | done, tested |
| Branding audit | zero unexplained references |
| Licence texts and notices shipped | done for `.deb`, `.rpm`, server archive |
| Official artwork | open: placeholder artwork in use |
| Production server address and key compiled into the client | open: needs the owner's server |
| Source offer URL (`VEESTADESK_SOURCE_URL`) | open |
| Code signing (Windows, macOS, Android) | open |
| Combined third-party licence notice | open |
| Hosting of the three repositories | open |
