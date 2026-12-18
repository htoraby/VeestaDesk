#!/usr/bin/env bash
# Veesta Desk Server tests: cargo unit tests plus a smoke test of the real
# binaries (version/help text, key pair tools, start-up, listening ports,
# key files, connection doctor).
#   run-server-tests.sh [--no-cargo]
# Env: VEESTA_SERVER_BIN=<dir with the three binaries> to test another build.
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
CARGO=1; [ "${1:-}" = "--no-cargo" ] && CARGO=0
BIN="$(server_bin_dir)" || die "server binaries not found (build first: scripts/build/build-server.sh)"
echo "== server binaries: $BIN"

if [ "$CARGO" -eq 1 ]; then
  echo "== cargo test (Rust $SERVER_RUST_VERSION)"
  if (cd "$SERVER_DIR" && cargo "+$SERVER_RUST_VERSION" test --release --locked 2>&1 | tee /tmp/veesta-server-cargo-test.log | grep -E "^test result|^running|FAILED|panicked" ); then
    if grep -q "test result: FAILED\|error\[" /tmp/veesta-server-cargo-test.log; then bad "cargo test"; else ok "cargo test ($(grep -c '^test .* ok$' /tmp/veesta-server-cargo-test.log) tests passed)"; fi
  else bad "cargo test did not run"; fi
  (cd "$SERVER_DIR" && git checkout -- db_v2.sqlite3 2>/dev/null || true)
fi

echo "== command line"
expect_out "veestadesk-hbbs --version"            '^veestadesk-hbbs [0-9]+\.[0-9]+\.[0-9]+' "$BIN/veestadesk-hbbs" --version
expect_out "veestadesk-hbbr --version"            '^veestadesk-hbbr [0-9]+\.[0-9]+\.[0-9]+' "$BIN/veestadesk-hbbr" --version
expect_out "veestadesk-utils version"             '^veestadesk-utils [0-9]+\.[0-9]+\.[0-9]+' "$BIN/veestadesk-utils" version
expect_out "hbbs help names the product"          'Veesta Desk ID/Rendezvous Server' "$BIN/veestadesk-hbbs" --help
expect_out "hbbr help names the product"          'Veesta Desk Relay Server' "$BIN/veestadesk-hbbr" --help
expect_out "utils help names the product"         'Veesta Desk Utilities' "$BIN/veestadesk-utils"
expect_out "help keeps the upstream attribution"  'modified version of RustDesk Server' "$BIN/veestadesk-hbbs" --help
expect_out "hbbs help lists --updates-dir"          '--updates-dir' "$BIN/veestadesk-hbbs" --help
for b in veestadesk-hbbs veestadesk-hbbr; do
  if "$BIN/$b" --help 2>&1 | grep -v 'modified version of RustDesk Server' | grep -qi 'rustdesk'; then bad "$b help has no other upstream branding"; else ok "$b help has no other upstream branding"; fi
done

echo "== key tools"
KP="$("$BIN/veestadesk-utils" genkeypair 2>&1)"
PUB="$(sed -n 's/^Public Key: *//p' <<<"$KP")"; SEC="$(sed -n 's/^Secret Key: *//p' <<<"$KP")"
[ -n "$PUB" ] && [ -n "$SEC" ] && ok "genkeypair produced a key pair" || bad "genkeypair"
expect_out "validatekeypair accepts the pair"     'Key pair is VALID' "$BIN/veestadesk-utils" validatekeypair "$PUB" "$SEC"
OTHER="$("$BIN/veestadesk-utils" genkeypair | sed -n 's/^Public Key: *//p')"
if "$BIN/veestadesk-utils" validatekeypair "$OTHER" "$SEC" 2>&1 | grep -q 'Key pair is VALID'; then bad "validatekeypair rejects a mismatched pair"; else ok "validatekeypair rejects a mismatched pair"; fi

echo "== start-up (isolated instance on ports 21115-21119)"
RUN="$(mktemp -d /tmp/veesta-server-test.XXXXXX)"
cleanup() { kill "${HBBS_PID:-}" "${HBBR_PID:-}" 2>/dev/null; wait 2>/dev/null; rm -rf "$RUN"; }
trap cleanup EXIT
# The service units run the servers with UMask=0077; do the same here.
(cd "$RUN" && umask 077 && exec "$BIN/veestadesk-hbbs" -r 127.0.0.1 -k _ > hbbs.log 2>&1) & HBBS_PID=$!
wait_for 10 test -s "$RUN/id_ed25519.pub" && ok "hbbs generated its key pair (id_ed25519, id_ed25519.pub)" || bad "hbbs key pair"
(cd "$RUN" && umask 077 && exec "$BIN/veestadesk-hbbr" -k _ > hbbr.log 2>&1) & HBBR_PID=$!
for p in 21114 21115 21116 21117 21118 21119; do
  wait_for 10 port_open "$p" && ok "TCP port $p is listening" || bad "TCP port $p is listening"
done
if ss -H -uln 2>/dev/null | grep -q ':21116 '; then ok "UDP port 21116 is bound"; else bad "UDP port 21116 is bound"; fi
[ "$(stat -c %a "$RUN/id_ed25519")" = "600" ] && ok "private key file mode is 600 under the service umask (0077)" || bad "private key file mode is $(stat -c %a "$RUN/id_ed25519" 2>/dev/null) under umask 0077"
SRV_PUB="$(cat "$RUN/id_ed25519.pub")"; SRV_SEC="$(cat "$RUN/id_ed25519")"
expect_out "server key pair validates"            'Key pair is VALID' "$BIN/veestadesk-utils" validatekeypair "$SRV_PUB" "$SRV_SEC"
grep -q "Key: $SRV_PUB" "$RUN/hbbs.log" && ok "hbbs logs the public key it enforces" || bad "hbbs log has the key"
grep -q "relay-servers=\[\"127.0.0.1\"\]" "$RUN/hbbs.log" && ok "hbbs accepted the relay server option" || bad "relay option"
expect_out "doctor reaches the local server"      'TCP Port 21116 \(hbbs\): OK' "$BIN/veestadesk-utils" doctor 127.0.0.1
if grep -qi "rustdesk" "$RUN/hbbs.log" "$RUN/hbbr.log"; then bad "server logs carry no upstream branding"; else ok "server logs carry no upstream branding"; fi
if kill -0 "$HBBS_PID" 2>/dev/null && kill -0 "$HBBR_PID" 2>/dev/null; then ok "both servers still running after the checks"; else bad "a server exited"; fi
[ -f "$RUN/db_v2.sqlite3" ] && ok "peer database created" || bad "peer database created"
grep -q "update files: serving $RUN/updates on" "$RUN/hbbs.log" && ok "hbbs serves client update files from ./updates" || bad "update listener start-up line"
[ "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:21114/updates/latest.json)" = 404 ] && ok "update listener answers (404 before a release is published)" || bad "update listener on 21114"
mkdir -p "$VEESTA_ROOT/reports/logs"; cp "$RUN/hbbs.log" "$VEESTA_ROOT/reports/logs/server-smoke-hbbs.log"; cp "$RUN/hbbr.log" "$VEESTA_ROOT/reports/logs/server-smoke-hbbr.log"
printf '%s\n' "binaries: $BIN" "${RESULTS[@]}" > "$VEESTA_ROOT/reports/logs/server-tests-results.txt"
summary "server tests"
