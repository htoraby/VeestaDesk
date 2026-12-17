#!/usr/bin/env bash
# Veesta Desk build environment — pinned versions and shared paths.
# Source this file from every script:  source "$(dirname "$0")/../env.sh"
#
# All versions below were taken from the upstream CI definitions of the
# selected releases (see reports/SOURCE_ANALYSIS.md) and are the versions the
# artifacts in artifacts/ were actually built with.

# --- workspace layout -------------------------------------------------------
VEESTA_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export VEESTA_ROOT
export CLIENT_DIR="$VEESTA_ROOT/veestadesk"
export SERVER_DIR="$VEESTA_ROOT/veestadesk-server"
export TOOLCHAINS_DIR="$VEESTA_ROOT/toolchains"
export ARTIFACTS_DIR="$VEESTA_ROOT/artifacts"
export BRANDING_DIR="$VEESTA_ROOT/branding"

# --- upstream pins ----------------------------------------------------------
export UPSTREAM_CLIENT_URL="https://github.com/rustdesk/rustdesk.git"
export UPSTREAM_CLIENT_TAG="1.5.5"
export UPSTREAM_CLIENT_SHA="c8fcee54fa301850cbe22190e0c2dc38ba4f67bf"
export UPSTREAM_SERVER_URL="https://github.com/rustdesk/rustdesk-server.git"
export UPSTREAM_SERVER_TAG="1.1.16"
export UPSTREAM_SERVER_SHA="73523b31cfd25d77dee862e6fc9f5e1fb5e485ef"
export UPSTREAM_HBB_COMMON_URL="https://github.com/rustdesk/hbb_common"
export UPSTREAM_HBB_COMMON_CLIENT_SHA="4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae"
export UPSTREAM_HBB_COMMON_SERVER_SHA="83419b6549636ee39dacef7776c473f5802e08d6"

# --- toolchain pins (from upstream .github/workflows) ------------------------
export CLIENT_RUST_VERSION="1.75.0"          # flutter-build.yml: RUST_VERSION "1.75"
export SERVER_RUST_VERSION="1.90.0"          # rustdesk-server build.yaml: toolchain "1.90"
export FLUTTER_VERSION="3.24.5"              # flutter-build.yml: FLUTTER_VERSION
export FLUTTER_SHA256="a7c82f551a9eae018e078f6bb186171e5a77920d35a3d75a61d9a593d0a9e4ae"
export FLUTTER_BRIDGE_VERSION="3.22.3"       # bridge.yml: default bridge is generated with 3.22.3
export FLUTTER_RUST_BRIDGE_VERSION="1.80.1"  # bridge.yml
export CARGO_EXPAND_VERSION="1.0.95"         # bridge.yml
export VCPKG_COMMIT_ID="9e593bb18ea69cc5095e012465dcd675a822ed0d"  # vcpkg 2026.07.29
export VCPKG_CMAKE_VERSION="4.3.0"           # vcpkg 2026.07.29 SPDX scripts need CMake >= 4.3
export VCPKG_TRIPLET="x64-linux"

# --- tool locations ---------------------------------------------------------
export FLUTTER_HOME="$TOOLCHAINS_DIR/flutter-$FLUTTER_VERSION"
export FLUTTER_BRIDGE_HOME="$TOOLCHAINS_DIR/flutter-$FLUTTER_BRIDGE_VERSION"
export VCPKG_ROOT="${VCPKG_ROOT:-$TOOLCHAINS_DIR/vcpkg}"
export CMAKE4_PREFIX="$TOOLCHAINS_DIR/cmake-$VCPKG_CMAKE_VERSION"
export PATH="$HOME/.cargo/bin:$PATH"

# Flutter refuses to run as root without this; harmless otherwise.
export FLUTTER_SUPPRESS_ANALYTICS=true
export PUB_CACHE="${PUB_CACHE:-$TOOLCHAINS_DIR/pub-cache}"

log()  { printf '\033[1;34m[veesta]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[veesta] ERROR:\033[0m %s\n' "$*" >&2; exit 1; }
