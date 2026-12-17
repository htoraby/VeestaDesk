#!/usr/bin/env bash
# Build the Linux x86-64 Flutter client and its .deb, following the upstream
# `build-rustdesk-linux` CI job:
#   1. cargo build --lib (cdylib) with features hwcodec,flutter,unix-file-copy-paste,drm,drm-wake
#   2. flutter pub get --enforce-lockfile
#   3. python3 build.py --flutter --skip-cargo   (flutter build linux --release + dpkg-deb)
# Usage: build-client-linux.sh [SOURCE_DIR]
# Env:   CLIENT_FEATURES   override the cargo feature list
#        SKIP_CARGO=1      reuse an existing core library
#        SKIP_BRIDGE=1     reuse existing generated bridge files
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
SRC="$(cd "${1:-$CLIENT_DIR}" && pwd)"
FEATURES="${CLIENT_FEATURES:-hwcodec,flutter,unix-file-copy-paste,drm,drm-wake}"
export RUSTUP_TOOLCHAIN="$CLIENT_RUST_VERSION"
export VCPKG_ROOT
export PATH="$FLUTTER_HOME/bin:$PATH"
export CARGO_INCREMENTAL=0
export DEB_ARCH="${DEB_ARCH:-amd64}"

# One cargo target directory is shared by every checkout of the client so
# third-party crates are compiled once (toolchains/cargo-target-client).
SHARED_TARGET="$TOOLCHAINS_DIR/cargo-target-client"
mkdir -p "$SHARED_TARGET"
if [ ! -e "$SRC/target" ]; then ln -s "$SHARED_TARGET" "$SRC/target"; fi

cd "$SRC"
[ -x "$VCPKG_ROOT/vcpkg" ] || die "vcpkg not prepared: run scripts/setup/prepare-vcpkg.sh"
[ -d "$VCPKG_ROOT/installed/$VCPKG_TRIPLET/lib" ] || die "vcpkg libraries missing"

if [ "${SKIP_BRIDGE:-0}" != "1" ] || [ ! -f src/bridge_generated.rs ]; then
  "$VEESTA_ROOT/scripts/build/generate-bridge.sh" "$SRC"
fi

if [ "${SKIP_CARGO:-0}" != "1" ]; then
  log "cargo build (Rust $CLIENT_RUST_VERSION, features: $FEATURES)"
  # Upstream CI edits Cargo.toml to build only the cdylib; `cargo rustc
  # --crate-type cdylib` does the same without touching the manifest.
  cargo rustc --locked --lib --release --features "$FEATURES" --crate-type cdylib
fi

log "flutter pub get"
(cd flutter && flutter pub get --enforce-lockfile)
log "build.py --flutter --skip-cargo"
python3 ./build.py --flutter --skip-cargo
ls -la ./*.deb
