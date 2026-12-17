#!/usr/bin/env bash
# Install the pinned Flutter SDKs into toolchains/.
#   flutter-3.24.5  — application build (with upstream's dropdown patch)
#   flutter-3.22.3  — bridge generation only (upstream bridge.yml)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
mkdir -p "$TOOLCHAINS_DIR"
BASE="https://storage.googleapis.com/flutter_infra_release/releases/stable/linux"

fetch_flutter() { # version dest [sha256]
  local ver="$1" dest="$2" sha="${3:-}" tarball="$TOOLCHAINS_DIR/flutter_linux_$1-stable.tar.xz"
  if [ -x "$dest/bin/flutter" ]; then log "Flutter $ver already present"; return; fi
  log "downloading Flutter $ver"
  curl -fL --retry 4 -o "$tarball" "$BASE/flutter_linux_${ver}-stable.tar.xz"
  if [ -n "$sha" ]; then echo "$sha  $tarball" | sha256sum -c -; fi
  local tmp; tmp="$(mktemp -d "$TOOLCHAINS_DIR/.flutter.XXXX")"
  tar -xf "$tarball" -C "$tmp"
  mv "$tmp/flutter" "$dest"; rmdir "$tmp"; rm -f "$tarball"
  git config --global --add safe.directory "$dest"
}

fetch_flutter "$FLUTTER_VERSION" "$FLUTTER_HOME" "$FLUTTER_SHA256"
# Upstream applies this patch to the 3.24.5 SDK before building.
PATCH="$CLIENT_DIR/.github/patches/flutter_3.24.4_dropdown_menu_enableFilter.diff"
if [ -f "$PATCH" ] && git -C "$FLUTTER_HOME" apply --check "$PATCH" 2>/dev/null; then
  log "applying upstream Flutter SDK patch (dropdown_menu enableFilter)"
  git -C "$FLUTTER_HOME" apply "$PATCH"
fi
"$FLUTTER_HOME/bin/flutter" config --no-analytics >/dev/null 2>&1 || true
"$FLUTTER_HOME/bin/flutter" precache --linux
"$FLUTTER_HOME/bin/flutter" --version

if [ "${SKIP_BRIDGE_TOOLS:-0}" != "1" ]; then
  fetch_flutter "$FLUTTER_BRIDGE_VERSION" "$FLUTTER_BRIDGE_HOME"
  "$FLUTTER_BRIDGE_HOME/bin/flutter" config --no-analytics >/dev/null 2>&1 || true
  "$FLUTTER_BRIDGE_HOME/bin/flutter" --version
fi
