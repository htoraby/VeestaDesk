# Veesta Desk release artifacts

Generated 2026-12-18T22:19:47Z by `scripts/release/collect-artifacts.sh`.
Client source: `ee012b11a86b1543bed864c6ee534b9de1772216` (upstream 1.5.5). Server source: `5680ddc83fad23c19107cce5a84a44f3b5e6b0d9` (upstream 1.1.16).

| File | Size | SHA-256 |
| --- | ---: | --- |
| `client/android/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/ios/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/linux/veestadesk-1.5.6-linux-x86_64-suse.rpm` | 34M | `1f3bdbef71068b55f39b90713da37aa2d54895f43e964c9fd42927d8e122ee99` |
| `client/linux/veestadesk-1.5.6-linux-x86_64.deb` | 27M | `d65aa973e61e61bbd8ff7410dc10b1cf939df09f67af5b926cb6896f1caf7356` |
| `client/linux/veestadesk-1.5.6-linux-x86_64.rpm` | 34M | `f03cbf5023217316cac255924bd50fa8e83d232c2d6f725dd6747b7e2c680dac` |
| `client/macos/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/windows/veestadesk-windows-x64-portable.zip` | 34M | `8cbe86d58ae6f948703846b67c31f60585669c7de0c66736621c3d3b385451bf` |
| `client/windows/veestadesk-windows-x64.exe` | 26M | `850a7fb825e552325a0c8c253b07d40d4a6e473cad9e6210c6316b8fa77aaffd` |
| `client/windows/veestadesk-windows-x64.msi` | 26M | `2fda17d98259100d279ac2d8b2a06778336dde4ef0987e4bd6cc9abffad48873` |
| `client/windows/veestadesk-windows-x86-portable.zip` | 19M | `a44c3e3023164add062ee2ce278800d78e30c9b16a8c902912922c70773bdee3` |
| `client/windows/veestadesk-windows-x86.exe` | 14M | `f50baf970211eb22a4da03dff16fa7e435a2f28bdb17070ced73a7696aa1b26b` |
| `server/docker/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `server/linux/bin/veestadesk-hbbr` | 3.3M | `4abbcd702aec47069dc39faafcb96096be8d69d8b59b580cf3b8334092ed8451` |
| `server/linux/bin/veestadesk-hbbs` | 7.1M | `ff90419d3e5588b575156df33a753e74e82794e3b4ed757701affd98b25bf517` |
| `server/linux/bin/veestadesk-utils` | 564K | `cd67b5c0fddc8f4bfceae524c13c2bb14f07b79008aaee053d26cb132bc28e0a` |
| `server/linux/server-upgrade.sh` | 60K | `81693099297dbd51fda25a3f78a8ad1f7433a876417c823f7bd37201082ad5ad` |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | 4.7M | `3b16c62a704b9db1ef437127d8f12e7ab1fbd473c78b38e68a28d27ac28e0832` |
| `server/windows/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `updates/veestadesk-update-bundle-1.5.6.tar.gz` | 63M | `251538dfb9949309bc722396e9ab5adf810e310096b6989fbc086bf64a400d60` |
| `updates/veestadesk-update-bundle-1.5.6.tar.gz.sha256` | 4.0K | `6da8bab066a65b579502dfda1587cfbf09d214a8af59ffdbc921fc8171eb1153` |

Verify with `sha256sum -c SHA256SUMS` in this directory.

The Windows files come from the GitHub Actions workflow .github/workflows/build-windows.yml (unsigned). No macOS, Android or iOS artifact has been built; those directories are intentionally empty.
