#!/usr/bin/env bash
# Veesta Desk client tests, the same commands upstream CI runs:
#   cargo test --locked --lib --features drm,drm-wake
#   cargo test --locked -p scrap --features drm
#   cargo test --locked -p clipboard --features unix-file-copy-paste
#   cargo test -p hbb_common branding           (Veesta Desk branding module)
#   flutter test --no-pub --timeout 60s         (after a client build)
# Usage: run-client-tests.sh [SOURCE_DIR] [--no-flutter]
# Logs: /tmp/veesta-client-*.log ; summary on stdout.
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
SRC="$CLIENT_DIR"; FLUTTER=1
for a in "$@"; do case "$a" in --no-flutter) FLUTTER=0 ;; *) SRC="$(cd "$a" && pwd)" ;; esac; done
export RUSTUP_TOOLCHAIN="$CLIENT_RUST_VERSION" VCPKG_ROOT
[ -e "$SRC/target" ] || ln -s "$TOOLCHAINS_DIR/cargo-target-client" "$SRC/target"
cd "$SRC"

run_cargo() { # label args...
  local label="$1"; shift
  local logf="/tmp/veesta-client-$label.log"
  echo "== cargo test $*"
  cargo test --locked "$@" > "$logf" 2>&1
  local rc=$? passed failed
  passed="$(grep -E '^test result:' "$logf" | sed -E 's/.* ([0-9]+) passed.*/\1/' | paste -sd+ | bc 2>/dev/null || echo 0)"
  failed="$(grep -E '^test result:' "$logf" | sed -E 's/.* ([0-9]+) failed.*/\1/' | paste -sd+ | bc 2>/dev/null || echo 0)"
  if [ "$rc" -eq 0 ]; then ok "$label: ${passed:-0} tests passed"; else bad "$label: ${passed:-0} passed, ${failed:-?} failed (see $logf)"; grep -E '^test .* FAILED|^error' "$logf" | head -20; fi
}
run_cargo hbb_common-branding -p hbb_common branding
run_cargo lib --lib --features drm,drm-wake
run_cargo scrap -p scrap --features drm
run_cargo clipboard -p clipboard --features unix-file-copy-paste

if [ "$FLUTTER" -eq 1 ]; then
  if [ -f flutter/lib/generated_bridge.dart ]; then
    echo "== flutter test"
    (cd flutter && PATH="$FLUTTER_HOME/bin:$PATH" flutter test --no-pub --timeout 60s > /tmp/veesta-client-flutter-test.log 2>&1)
    rc=$?
    tail -1 /tmp/veesta-client-flutter-test.log | tr '\r' '\n' | tail -1
    if [ "$rc" -eq 0 ]; then ok "flutter test: $(tr '\r' '\n' < /tmp/veesta-client-flutter-test.log | grep -aoE '\+[0-9]+( ~[0-9]+)?: All tests passed' | tail -1)"; else bad "flutter test failed (see /tmp/veesta-client-flutter-test.log)"; fi
  else
    bad "flutter test skipped: bridge not generated (build the client first)"
  fi
fi
mkdir -p "$VEESTA_ROOT/reports/logs"; printf '%s\n' "${RESULTS[@]}" > "$VEESTA_ROOT/reports/logs/client-tests-results.txt"
summary "client tests"
