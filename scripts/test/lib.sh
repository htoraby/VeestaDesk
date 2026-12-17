#!/usr/bin/env bash
# Helpers shared by the Veesta Desk test scripts.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"

PASS=0; FAIL=0; RESULTS=()
ok()   { PASS=$((PASS+1)); RESULTS+=("PASS  $*"); printf '  \033[32mPASS\033[0m  %s\n' "$*"; }
bad()  { FAIL=$((FAIL+1)); RESULTS+=("FAIL  $*"); printf '  \033[31mFAIL\033[0m  %s\n' "$*"; }
check() { # description command...
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}
expect_out() { # description regex command...
  local d="$1" rx="$2"; shift 2
  local out; out="$("$@" 2>&1 || true)"
  if grep -Eq -- "$rx" <<<"$out"; then ok "$d"; else bad "$d (got: $(head -c 200 <<<"$out" | tr '\n' ' '))"; fi
}
summary() {
  echo; echo "== $1: $PASS passed, $FAIL failed =="
  [ "$FAIL" -eq 0 ]
}
wait_for() { # seconds command...
  local t="$1"; shift
  local i=0
  while [ $i -lt $((t*5)) ]; do "$@" >/dev/null 2>&1 && return 0; sleep 0.2; i=$((i+1)); done
  return 1
}
port_open() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }

# Locate the server binaries: explicit dir, release build, or installed copy.
server_bin_dir() {
  local d
  for d in "${VEESTA_SERVER_BIN:-}" "$SERVER_DIR/target/release" "$ARTIFACTS_DIR/server/linux/bin" /opt/veestadesk-server/bin; do
    [ -n "$d" ] && [ -x "$d/veestadesk-hbbs" ] && { echo "$d"; return 0; }
  done
  return 1
}
