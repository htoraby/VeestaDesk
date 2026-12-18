# Veesta Desk release artifacts

Generated 2026-12-18T16:51:54Z by `scripts/release/collect-artifacts.sh`.
Client source: `78c05449a82bbf742d5333c368248cdd3ba1041b` (upstream 1.5.5). Server source: `3bf5928670ce37d8e6565c28f1b7b0d4922f320d` (upstream 1.1.16).

| File | Size | SHA-256 |
| --- | ---: | --- |
| `client/android/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/ios/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/linux/veestadesk-1.5.5-linux-x86_64-suse.rpm` | 34M | `d278883f35fb8d994582b41cf0ec5e073c4fdfde736de5015b559f685075c72e` |
| `client/linux/veestadesk-1.5.5-linux-x86_64.deb` | 27M | `df84525a95f1263e7ee74566e27b02df98493373c76c76791bb0fbefbbcdf5b5` |
| `client/linux/veestadesk-1.5.5-linux-x86_64.rpm` | 34M | `1350c3f58616145f757357d2cb36ba37026d81e8a45fa279d759e7622d53d22c` |
| `client/macos/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `client/windows/veestadesk-windows-x64-portable.zip` | 34M | `fa6f672266b574e66eeb7e9f561fbb69e31e18915f5675d753cc2b9deff934ee` |
| `client/windows/veestadesk-windows-x64.exe` | 25M | `3a23b38ebed1de3659611b820011b3190f5454ab03749be4d5bec1487f86867b` |
| `client/windows/veestadesk-windows-x64.msi` | 26M | `718d7474c763566351de556031c021dc8525530d7b594ac1956c2ae39616502a` |
| `server/docker/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |
| `server/linux/bin/veestadesk-hbbr` | 3.3M | `4abbcd702aec47069dc39faafcb96096be8d69d8b59b580cf3b8334092ed8451` |
| `server/linux/bin/veestadesk-hbbs` | 5.8M | `5e30c1b26c04df26c8539d868f63200bd9b576a92e25a8b08f3c2cabc9ab3462` |
| `server/linux/bin/veestadesk-utils` | 564K | `cd67b5c0fddc8f4bfceae524c13c2bb14f07b79008aaee053d26cb132bc28e0a` |
| `server/linux/veestadesk-server-1.1.16-linux-x86_64.tar.gz` | 4.2M | `f17ae5b4b15ad48ac1971672d08f0bd3c9add419ce4579bb6f3b791666d450a5` |
| `server/windows/README.md` | 4.0K | `5bb0e125e23e79af74e9d2f3d264a55731202b63f686f7f7df9dbce39a89a280` |

Verify with `sha256sum -c SHA256SUMS` in this directory.

The Windows files come from the GitHub Actions workflow .github/workflows/build-windows.yml (unsigned). No macOS, Android or iOS artifact has been built; those directories are intentionally empty.
