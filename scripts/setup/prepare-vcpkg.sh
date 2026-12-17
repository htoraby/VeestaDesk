#!/usr/bin/env bash
# Clone vcpkg at the pinned commit and build the client's native dependencies
# (aom, libjpeg-turbo, opus, libvpx, libyuv, ffmpeg, ...) from veestadesk/vcpkg.json.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
mkdir -p "$TOOLCHAINS_DIR"

# vcpkg 2026.07.29 needs CMake >= 4.3; Ubuntu 24.04 ships 3.28. Install the
# pinned CMake privately (pip wheel) and put it first on PATH for vcpkg only.
if [ ! -x "$CMAKE4_PREFIX/bin/cmake" ]; then
  log "installing CMake $VCPKG_CMAKE_VERSION into $CMAKE4_PREFIX"
  python3 -m venv "$CMAKE4_PREFIX"
  "$CMAKE4_PREFIX/bin/pip" install --quiet "cmake==$VCPKG_CMAKE_VERSION"
fi
export PATH="$CMAKE4_PREFIX/bin:$PATH"
cmake --version | head -1

if [ ! -d "$VCPKG_ROOT/.git" ]; then
  log "cloning vcpkg"
  git clone https://github.com/microsoft/vcpkg "$VCPKG_ROOT"
fi
git -C "$VCPKG_ROOT" fetch --quiet origin "$VCPKG_COMMIT_ID" || git -C "$VCPKG_ROOT" fetch --quiet origin
git -C "$VCPKG_ROOT" checkout --quiet "$VCPKG_COMMIT_ID"
[ -x "$VCPKG_ROOT/vcpkg" ] || "$VCPKG_ROOT/bootstrap-vcpkg.sh" -disableMetrics

log "installing vcpkg dependencies for $VCPKG_TRIPLET (this takes a while)"
cd "$CLIENT_DIR"
export VCPKG_BINARY_SOURCES="${VCPKG_BINARY_SOURCES:-clear;files,$TOOLCHAINS_DIR/vcpkg-binary-cache,readwrite}"
mkdir -p "$TOOLCHAINS_DIR/vcpkg-binary-cache"
# Reproduce GitHub source tarballs from git when direct archive downloads are
# refused (see vcpkg-asset-fetch.sh). vcpkg verifies every file's SHA-512.
if [ -z "${X_VCPKG_ASSET_SOURCES:-}" ]; then
  export X_VCPKG_ASSET_SOURCES="clear;x-script,$VEESTA_ROOT/scripts/setup/vcpkg-asset-fetch.sh {url} {sha512} {dst}"
fi
"$VCPKG_ROOT/vcpkg" install --triplet "$VCPKG_TRIPLET" --x-install-root="$VCPKG_ROOT/installed"
ls "$VCPKG_ROOT/installed/$VCPKG_TRIPLET/lib" | head -40
