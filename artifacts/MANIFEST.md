# Veesta Desk release artifacts

Generated 2026-12-18T01:18:52Z by `scripts/release/collect-artifacts.sh`.
Client source: `78c05449a82bbf742d5333c368248cdd3ba1041b` (upstream 1.5.5). Server source: `3bf5928670ce37d8e6565c28f1b7b0d4922f320d` (upstream 1.1.16).

| File | Size | SHA-256 |
| --- | ---: | --- |
| `client/android/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/ios/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/linux/veestadesk-1.5.5-linux-x86_64-suse.rpm` | 34M | `1d55e99ff0a6b39138663cdbb624e073ac8f938e50ea0adaefbdb510c5cfcde6` |
| `client/linux/veestadesk-1.5.5-linux-x86_64.deb` | 27M | `5e3e1f908c1d2b5ab0bcdf6919f8d831a5006b670c13c1753350799b8b170dbe` |
| `client/linux/veestadesk-1.5.5-linux-x86_64.rpm` | 34M | `ac6aafbbf7a71b76778239d51be591bdd2c24afc94ff54ebf0c85b2a27a3d333` |
| `client/macos/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/windows/veestadesk-windows-x64-portable.zip` | 34M | `fa6f672266b574e66eeb7e9f561fbb69e31e18915f5675d753cc2b9deff934ee` |
| `client/windows/veestadesk-windows-x64.exe` | 25M | `3a23b38ebed1de3659611b820011b3190f5454ab03749be4d5bec1487f86867b` |
| `client/windows/veestadesk-windows-x64.msi` | 26M | `718d7474c763566351de556031c021dc8525530d7b594ac1956c2ae39616502a` |
| `server/docker/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `server/linux/bin/veestadesk-hbbr` | 3.3M | `4abbcd702aec47069dc39faafcb96096be8d69d8b59b580cf3b8334092ed8451` |
| `server/linux/bin/veestadesk-hbbs` | 5.8M | `e2884e868054391c28202ac0ee45a73163297851f7a1b5906bbbed99ce62b1dd` |
| `server/linux/bin/veestadesk-utils` | 564K | `cd67b5c0fddc8f4bfceae524c13c2bb14f07b79008aaee053d26cb132bc28e0a` |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | 4.2M | `1f61a0e00a460a6423a5ecf9f69e1c128ca35c1f436dc747d883638f1ee56dc6` |
| `server/windows/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |

Verify with `sha256sum -c SHA256SUMS` in this directory.

The Windows files come from the GitHub Actions workflow .github/workflows/build-windows.yml (unsigned). No macOS, Android or iOS artifact has been built; those directories are intentionally empty.
