#!/usr/bin/env bash
# Generate the Rust <-> Dart bridge (flutter_rust_bridge 1.80.1), following
# upstream .github/workflows/bridge.yml: the default bridge is generated with
# Flutter 3.22.3 against a temporarily adjusted pubspec, which is restored
# afterwards. Outputs (all git-ignored or regenerated on every build):
#   src/bridge_generated.rs, src/bridge_generated.io.rs,
#   flutter/lib/generated_bridge.dart, flutter/lib/generated_bridge.freezed.dart,
#   flutter/{macos,ios}/Runner/bridge_generated.h
# Usage: generate-bridge.sh [SOURCE_DIR]
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
SRC="$(cd "${1:-$CLIENT_DIR}" && pwd)"
export RUSTUP_TOOLCHAIN="$CLIENT_RUST_VERSION"
export VCPKG_ROOT
export PATH="$FLUTTER_BRIDGE_HOME/bin:$PATH"
cd "$SRC"

restore() {
  cp -f "$TMP/pubspec.yaml" flutter/pubspec.yaml
  cp -f "$TMP/pubspec.lock" flutter/pubspec.lock
  rm -rf "$TMP"
}
TMP="$(mktemp -d)"; cp flutter/pubspec.yaml flutter/pubspec.lock "$TMP/"; trap restore EXIT

# extended_text 14 needs a newer Dart than Flutter 3.22.3 ships (upstream workaround).
sed -i -e 's/extended_text: 14.0.0/extended_text: 13.0.0/g' flutter/pubspec.yaml
git apply .github/patches/flutter_3.22_bridge_pubspec.lock.diff
(cd flutter && flutter pub get --enforce-lockfile)

log "running flutter_rust_bridge_codegen in $SRC"
flutter_rust_bridge_codegen \
  --rust-input ./src/flutter_ffi.rs \
  --dart-output ./flutter/lib/generated_bridge.dart \
  --c-output ./flutter/macos/Runner/bridge_generated.h
cp ./flutter/macos/Runner/bridge_generated.h ./flutter/ios/Runner/bridge_generated.h
ls -la src/bridge_generated*.rs flutter/lib/generated_bridge*.dart
