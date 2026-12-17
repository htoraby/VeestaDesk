# toolchains/

Downloaded SDKs and build caches live here. Nothing in this directory is
committed except this file; everything is recreated by the setup scripts.

| Path | Created by | Contents |
| --- | --- | --- |
| `flutter-3.24.5/` | `scripts/setup/install-flutter.sh` | Flutter SDK used to build the client (with upstream's `dropdown_menu` patch applied) |
| `flutter-3.22.3/` | `scripts/setup/install-flutter.sh` | Flutter SDK used only to generate the Rust↔Dart bridge |
| `vcpkg/` | `scripts/setup/prepare-vcpkg.sh` | vcpkg at the pinned commit, plus the built native libraries in `vcpkg/installed/x64-linux` |
| `vcpkg-binary-cache/` | `scripts/setup/prepare-vcpkg.sh` | vcpkg binary cache (speeds up rebuilds) |
| `cmake-4.3.0/` | `scripts/setup/prepare-vcpkg.sh` | Private CMake required by the pinned vcpkg |
| `pub-cache/` | Flutter | Dart package cache |

Rust toolchains are managed by `rustup` in `~/.rustup` (see `scripts/setup/install-rust.sh`).
Pinned versions are defined once, in `scripts/env.sh`.
