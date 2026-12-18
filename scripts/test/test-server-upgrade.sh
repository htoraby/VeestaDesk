#!/usr/bin/env bash
# Exercise scripts/release/server-upgrade.sh without touching this machine's
# real installation: every run uses VEESTA_UPGRADE_ROOT (the package scripts
# then stage into it via DESTDIR, systemd is never used and the new services
# are not started by the script). What is real:
#   - argument parsing, archive selection, SHA-256 verification (file:// mirror)
#   - detection of real running "hbbs"/"hbbr" processes (copies of the Veesta
#     binaries under the upstream names) on test ports 31115-31119, with a
#     generated test key pair, options, environment and a database
#   - key-mismatch refusal, --dry-run, unsupported supervisor refusal
#   - migration: install, settings carried over, stop (SIGTERM), consistent
#     copy, ownership-independent modes, backup directory, log without secrets
#   - rollback after a simulated failure (the old processes are relaunched)
#   - the migrated layout is then started the way the unit files start it and
#     must use the carried-over key (no new key generated)
#   - update mode (deploy/update.sh) on the staged installation
#   - Docker (only if a Docker daemon is reachable): containers from a locally
#     built image tagged rustdesk/rustdesk-server:veesta-test (FROM scratch,
#     no download), stop/docker cp/restart-policy/rollback
# Not exercised (no systemd here): systemctl stop/disable/enable/start of old
# and new units, deploy/start.sh, unit verification after start, pm2.
#   sudo test-server-upgrade.sh [ARCHIVE]
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
[ "$(id -u)" -eq 0 ] || die "run as root"
UP="$VEESTA_ROOT/scripts/release/server-upgrade.sh"
ARCHIVE="${1:-$(ls "$ARTIFACTS_DIR"/server/linux/veestadesk-server-*-linux-x86_64.tar.gz 2>/dev/null | head -1)}"
[ -f "$ARCHIVE" ] || die "release archive not found (run scripts/release/package-server.sh)"
NAME="$(basename "$ARCHIVE")"
for p in 31115 31116 31117 31118 31119 31125 31126 31127 31128 31129; do port_open "$p" && die "test port $p is in use"; done
pgrep -x 'hbbs|hbbr|veestadesk-hbbs|veestadesk-hbbr' >/dev/null && die "a hbbs/hbbr process already runs on this machine; the detector would see it"

WORK="$(mktemp -d /tmp/veesta-upgrade-test.XXXXXX)"
DOCKER_USED=0
kill_test_procs() {
  local d pid
  for d in /proc/[0-9]*; do
    pid="${d#/proc/}"
    case "$(cat "$d/comm" 2>/dev/null)" in hbbs|hbbr|veestadesk-hbbs|veestadesk-hbbr) ;; *) continue ;; esac
    case "$(readlink "$d/cwd" 2>/dev/null)" in "$WORK"*) kill "$pid" 2>/dev/null ;; esac
  done
  sleep 1
}
cleanup() {
  kill_test_procs
  if [ "$DOCKER_USED" = 1 ]; then
    docker rm -f vt-hbbs vt-hbbr vt-hbbs2 >/dev/null 2>&1
    docker rmi rustdesk/rustdesk-server:veesta-test >/dev/null 2>&1
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

BIN="$WORK/bin"; mkdir -p "$BIN"
tar -xzf "$ARCHIVE" -C "$WORK"; REL="$(echo "$WORK"/veestadesk-server-*)"
cp "$REL/bin/veestadesk-hbbs" "$BIN/hbbs"; cp "$REL/bin/veestadesk-hbbr" "$BIN/hbbr"
# Test key pair (generated here, used only by this test).
read -r PK SK < <("$REL/bin/veestadesk-utils" genkeypair | awk '/Public Key/{p=$3} /Secret Key/{s=$3} END{print p, s}')
[ -n "$PK" ] && [ -n "$SK" ] || die "could not generate a test key pair"
echo "== archive: $NAME   test public key: $PK"

# run_up NAME [env...] -- args : run the upgrade script, output in $WORK/NAME.out, rc in RC
run_up() {
  local name="$1"; shift; local envs=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do envs+=("$1"); shift; done; shift
  ( cd "${RUN_CWD:-$WORK}" && timeout 300 env "${envs[@]}" bash "${UP_COPY:-$UP}" "$@" ) > "$WORK/$name.out" 2>&1 < /dev/null
  RC=$?
}
out_has()  { grep -Eq -- "$2" "$WORK/$1.out"; }
rx() { printf '%s' "$1" | sed 's/[][\.*^$+?(){}|]/\\&/g'; }   # literal text as an ERE
check_out() { # description name regex
  if out_has "$2" "$3"; then ok "$1"; else bad "$1 (pattern: $3)"; tail -n 15 "$WORK/$2.out" | sed 's/^/        /'; fi
}
newroot() { local r; r="$(mktemp -d "$WORK/root.XXXX")"; printf '%s' "$r"; }
only_log_in() { [ "$(find "$1" -type f | grep -vc '/var/log/veestadesk-server-upgrade-')" = 0 ]; }

# Old upstream-style server: plain processes named hbbs/hbbr in OLD.
OLD="$WORK/old-server"
start_old() {
  mkdir -p "$OLD"
  printf '%s' "$SK" > "$OLD/id_ed25519"; printf '%s' "$PK" > "$OLD/id_ed25519.pub"; chmod 600 "$OLD/id_ed25519"
  [ -f "$OLD/db_v2.sqlite3" ] || sqlite3 "$OLD/db_v2.sqlite3" "create table upgrade_marker(x); insert into upgrade_marker values('keep-me');"
  (cd "$OLD" && ALWAYS_USE_RELAY=Y exec setsid "$BIN/hbbs" -p 31116 -r relay.example.com:31117 --mask=10.0.0.0/8 >> "$OLD/hbbs.out" 2>&1 < /dev/null &)
  (cd "$OLD" && exec setsid "$BIN/hbbr" -p 31117 >> "$OLD/hbbr.out" 2>&1 < /dev/null &)
  wait_for 15 port_open 31116 && wait_for 15 port_open 31117
}
old_pids() { ps -C hbbs,hbbr -o pid=,stat= | awk '$2 !~ /Z/ {print $1}' | sort | tr '\n' ' '; }   # zombies excluded

echo "== argument parsing"
run_up help -- --help; [ "$RC" = 0 ] && out_has help 'expected-key' && ok "--help prints usage" || bad "--help"
run_up badopt -- --bogus; [ "$RC" = 2 ] && ok "unknown option is refused (exit 2)" || bad "unknown option rc=$RC"
run_up badkey -- --expected-key notakey; [ "$RC" = 2 ] && ok "malformed --expected-key is refused" || bad "malformed key rc=$RC"
R0="$(newroot)"; run_up notar VEESTA_UPGRADE_ROOT="$R0" -- --tarball /nonexistent.tar.gz --dry-run
[ "$RC" = 1 ] && out_has notar 'tarball not found' && ok "missing --tarball file is refused" || bad "missing tarball rc=$RC"

echo "== archive selection and checksum"
# next to the script
SD="$WORK/scriptdir"; mkdir -p "$SD"; cp "$UP" "$SD/"; cp "$ARCHIVE" "$SD/"
R0="$(newroot)"; UP_COPY="$SD/server-upgrade.sh" RUN_CWD="$WORK" run_up nextto VEESTA_UPGRADE_ROOT="$R0" -- --dry-run
check_out "archive next to the script is used" nextto "using local archive $SD/$NAME"
check_out "no SHA256SUMS next to a local archive: reported as not verified" nextto 'not verified'
# in the current directory
CD="$WORK/cwd"; mkdir -p "$CD"; cp "$ARCHIVE" "$CD/"; cp "$UP" "$WORK/up-alone.sh"
R0="$(newroot)"; UP_COPY="$WORK/up-alone.sh" RUN_CWD="$CD" run_up incwd VEESTA_UPGRADE_ROOT="$R0" -- --dry-run
check_out "archive in the current directory is used" incwd "using local archive $CD/$NAME"
# download from a mirror (file://), verified
MIR="$WORK/mirror"; mkdir -p "$MIR/server/linux"; cp "$ARCHIVE" "$MIR/server/linux/$NAME"
cp "$ARTIFACTS_DIR/SHA256SUMS" "$MIR/SHA256SUMS"
mkdir -p "$WORK/empty"; cp "$UP" "$WORK/empty/up.sh"
R0="$(newroot)"; UP_COPY="$WORK/empty/up.sh" RUN_CWD="$WORK/empty" run_up dl VEESTA_UPGRADE_ROOT="$R0" VEESTA_UPGRADE_BASE_URL="file://$MIR" -- --dry-run
[ "$RC" = 0 ] && ok "download path works (file:// mirror)" || bad "download rc=$RC"
check_out "downloaded archive verified against SHA256SUMS" dl 'SHA-256 verified'
sed -i "s#^[0-9a-f]\{64\}\(  server/linux/$NAME\)#0000000000000000000000000000000000000000000000000000000000000000\1#" "$MIR/SHA256SUMS"
R0="$(newroot)"; UP_COPY="$WORK/empty/up.sh" RUN_CWD="$WORK/empty" run_up dlbad VEESTA_UPGRADE_ROOT="$R0" VEESTA_UPGRADE_BASE_URL="file://$MIR" -- --dry-run
[ "$RC" = 1 ] && out_has dlbad 'SHA-256 mismatch' && ok "checksum mismatch aborts" || bad "checksum mismatch rc=$RC"
grep -v "server/linux/$NAME" "$ARTIFACTS_DIR/SHA256SUMS" > "$MIR/SHA256SUMS"
R0="$(newroot)"; UP_COPY="$WORK/empty/up.sh" RUN_CWD="$WORK/empty" run_up dlnone VEESTA_UPGRADE_ROOT="$R0" VEESTA_UPGRADE_BASE_URL="file://$MIR" -- --dry-run
[ "$RC" = 1 ] && out_has dlnone 'has no entry' && ok "missing checksum entry for a download aborts" || bad "missing entry rc=$RC"
# local archive with a wrong SHA256SUMS next to it
printf '%s  server/linux/%s\n' "$(printf '1%.0s' $(seq 64))" "$NAME" > "$SD/SHA256SUMS"
R0="$(newroot)"; UP_COPY="$SD/server-upgrade.sh" run_up localbad VEESTA_UPGRADE_ROOT="$R0" -- --dry-run
[ "$RC" = 1 ] && out_has localbad 'SHA-256 mismatch' && ok "local archive with a mismatching SHA256SUMS aborts" || bad "local mismatch rc=$RC"
R0="$(newroot)"; run_up localok VEESTA_UPGRADE_ROOT="$R0" -- --tarball "$ARCHIVE" --dry-run
check_out "repository archive verified against artifacts/SHA256SUMS" localok 'SHA-256 verified'

echo "== fresh host (nothing installed, nothing running)"
R0="$(newroot)"; run_up fresh VEESTA_UPGRADE_ROOT="$R0" -- --tarball "$ARCHIVE" --yes
[ "$RC" = 1 ] && out_has fresh 'FRESH INSTALL' && out_has fresh 'aborted' && ok "fresh install needs explicit confirmation even with --yes" || bad "fresh rc=$RC"
only_log_in "$R0" && ok "aborted fresh install changed nothing" || bad "aborted fresh install left files"

echo "== detection of a running upstream-style server (plain processes)"
start_old && ok "old hbbs/hbbr started on 31116/31117 from $OLD" || bad "old server did not start"
BEFORE_PIDS="$(old_pids)"
R1="$(newroot)"; run_up detect VEESTA_UPGRADE_ROOT="$R1" -- --tarball "$ARCHIVE" --dry-run --expected-key "$PK"
[ "$RC" = 0 ] && ok "--dry-run with the matching key succeeds" || { bad "dry-run rc=$RC"; tail -20 "$WORK/detect.out"; }
check_out "hbbs process found with its cwd" detect "process [0-9]+: hbbs exe=$BIN/hbbs cwd=$OLD .*managed-by=bare"
check_out "hbbr process found" detect "process [0-9]+: hbbr exe=$BIN/hbbr cwd=$OLD"
check_out "environment ALWAYS_USE_RELAY seen" detect 'env ALWAYS_USE_RELAY=Y'
check_out "key pair in the cwd found and matched" detect "key pair in $OLD: public key $(rx "$PK") \(matches the expected key\)"
check_out "mode is MIGRATE" detect 'mode: MIGRATE'
check_out "ports mapped (HBBS_PORT=31116, HBBR_PORT=31117)" detect 'HBBS_PORT=31116  HBBR_PORT=31117'
check_out "relay mapped to RELAY_SERVERS" detect 'RELAY_SERVERS=relay.example.com:31117'
check_out "--mask mapped to HBBS_EXTRA_ARGS" detect 'HBBS_EXTRA_ARGS=--mask=10.0.0.0/8'
check_out "ALWAYS_USE_RELAY carried as environment" detect 'ALWAYS_USE_RELAY=Y \(environment'
check_out "hbbs default key policy -> KEY=_" detect 'KEY=_ .*HBBR_KEY=<empty>'
check_out "relay without key keeps 'no key' via drop-in" detect 'old hbbr ran WITHOUT a key'
check_out "numbered plan printed" detect '^  4\. stop the old server: SIGTERM pid'
check_out "--dry-run says nothing changed" detect 'dry-run: nothing was changed'
[ "$(old_pids)" = "$BEFORE_PIDS" ] && ok "--dry-run left the old processes running" || bad "--dry-run changed processes"
only_log_in "$R1" && ok "--dry-run created nothing but its log" || bad "--dry-run created files: $(find "$R1" -type f | head -3)"

echo "== key mismatch refusal"
R2="$(newroot)"; run_up mismatch VEESTA_UPGRADE_ROOT="$R2" -- --tarball "$ARCHIVE" --yes
[ "$RC" = 1 ] && ok "default expected key (production key) != test key: refused" || bad "mismatch rc=$RC"
check_out "refusal names both keys" mismatch "public key $(rx "$PK"), but the expected key is $(rx b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=)"
check_out "refusal says nothing was changed" mismatch 'Nothing was changed'
[ "$(old_pids)" = "$BEFORE_PIDS" ] && ok "old processes untouched after the refusal" || bad "processes changed"
only_log_in "$R2" && ok "nothing installed after the refusal" || bad "files created after refusal"
R2="$(newroot)"; run_up forcekey VEESTA_UPGRADE_ROOT="$R2" -- --tarball "$ARCHIVE" --dry-run --force-key
check_out "--force-key turns the refusal into a loud warning" forcekey 'WARNING: --force-key'

echo "== failure before the stop (configure step)"
R3="$(newroot)"; run_up failcfg VEESTA_UPGRADE_ROOT="$R3" VEESTA_UPGRADE_TEST_FAIL_AT=configure -- --tarball "$ARCHIVE" --yes --expected-key "$PK"
[ "$RC" = 1 ] && out_has failcfg 'old server was NOT stopped' && ok "failure before the stop leaves the old server alone" || bad "failcfg rc=$RC"
[ "$(old_pids)" = "$BEFORE_PIDS" ] && ok "old processes still the same pids" || bad "old processes changed"

echo "== failure after the stop -> rollback"
R4="$(newroot)"; run_up failcopy VEESTA_UPGRADE_ROOT="$R4" VEESTA_UPGRADE_TEST_FAIL_AT=copy -- --tarball "$ARCHIVE" --yes --expected-key "$PK"
[ "$RC" = 1 ] && ok "simulated failure after the copy exits 1" || bad "failcopy rc=$RC"
check_out "rollback announced loudly" failcopy 'ROLLING BACK'
check_out "relaunch of the old hbbs logged" failcopy 'relaunch hbbs in '
wait_for 15 port_open 31116 && wait_for 15 port_open 31117 && ok "old server listens again after the rollback" || bad "old server not back"
AFTER_PIDS="$(old_pids)"
[ -n "$AFTER_PIDS" ] && [ "$AFTER_PIDS" != "$BEFORE_PIDS" ] && ok "old hbbs/hbbr run again (new pids $AFTER_PIDS)" || bad "rollback pids: '$AFTER_PIDS'"
NP="$(pgrep -x hbbs | head -1)"
[ "$(readlink "/proc/$NP/cwd")" = "$OLD" ] && ok "relaunched hbbs runs in its old directory" || bad "relaunched cwd"
grep -q -- "-p 31116 -r relay.example.com:31117 --mask=10.0.0.0/8" <<<"$(tr '\0' ' ' < "/proc/$NP/cmdline")" && ok "relaunched hbbs has its old arguments" || bad "relaunched args"
grep -qx 'ALWAYS_USE_RELAY=Y' <<<"$(tr '\0' '\n' < "/proc/$NP/environ")" && ok "relaunched hbbs has its old environment" || bad "relaunched env"
[ "$(cat "$OLD/id_ed25519.pub")" = "$PK" ] && ok "old key pair untouched" || bad "old key changed"
BEFORE_PIDS="$AFTER_PIDS"

echo "== migration (plain processes)"
R5="$(newroot)"; run_up migrate VEESTA_UPGRADE_ROOT="$R5" -- --tarball "$ARCHIVE" --yes --expected-key "$PK"
[ "$RC" = 0 ] && ok "migration succeeded" || { bad "migration rc=$RC"; tail -30 "$WORK/migrate.out"; }
[ -z "$(old_pids)" ] && ok "old hbbs/hbbr were stopped" || bad "old processes still running: $(old_pids)"
D="$R5/var/lib/veestadesk-server"; C="$R5/etc/veestadesk-server/veestadesk-server.conf"
[ -x "$R5/opt/veestadesk-server/bin/veestadesk-hbbs" ] && ok "package installed (staged)" || bad "package not installed"
[ "$(tail -c 32 < <(base64 -d "$D/id_ed25519") | base64 -w0)" = "$PK" ] && ok "migrated id_ed25519 holds the old key" || bad "migrated key differs"
[ "$(stat -c %a "$D/id_ed25519")" = 600 ] && ok "private key mode 0600" || bad "private key mode $(stat -c %a "$D/id_ed25519")"
[ "$(cat "$D/id_ed25519.pub")" = "$PK" ] && ok "id_ed25519.pub written" || bad "pub"
[ "$(sqlite3 "$D/db_v2.sqlite3" 'select x from upgrade_marker')" = keep-me ] && ok "database carried over (marker row present)" || bad "database not carried over"
sqlite3 "$D/db_v2.sqlite3" 'select count(*) from peer' >/dev/null 2>&1 && ok "database has the server's peer table" || bad "peer table"
for kv in HBBS_PORT=31116 HBBR_PORT=31117 RELAY_SERVERS=relay.example.com:31117 KEY=_ HBBS_EXTRA_ARGS=--mask=10.0.0.0/8 ALWAYS_USE_RELAY=Y HBBR_KEY=; do
  grep -qx "$kv" "$C" && ok "configuration: $kv" || bad "configuration lacks $kv"
done
[ "$(stat -c %a "$C")" = 640 ] && ok "configuration mode 0640" || bad "conf mode"
DROP="$R5/etc/systemd/system/veestadesk-hbbr.service.d/50-upgrade-key-policy.conf"
grep -q -- '-k ${HBBR_KEY}' "$DROP" 2>/dev/null && ok "relay key-policy drop-in written" || bad "drop-in missing"
command -v systemd-analyze >/dev/null && { mkdir -p "$WORK/units/veestadesk-hbbr.service.d"; cp "$R5/etc/systemd/system/veestadesk-hbb"?.service "$WORK/units/"; cp "$DROP" "$WORK/units/veestadesk-hbbr.service.d/";
  if [ -n "$(SYSTEMD_UNIT_PATH="$WORK/units:" systemd-analyze verify "$WORK/units/veestadesk-hbbr.service" 2>&1 | grep -v '^$' | grep -v 'is not executable')" ]; then bad "systemd-analyze verify with the drop-in: $(SYSTEMD_UNIT_PATH="$WORK/units:" systemd-analyze verify "$WORK/units/veestadesk-hbbr.service" 2>&1 | head -2)"; else ok "systemd-analyze verify: hbbr unit + drop-in valid (missing staged binary path ignored)"; fi; }
BK="$(echo "$R5"/root/veestadesk-server-upgrade-*)"
[ -d "$BK" ] && [ "$(stat -c %a "$BK")" = 700 ] && ok "backup directory $(basename "$BK") is 0700" || bad "backup dir"
[ -s "$BK/data-after-stop/id_ed25519" ] && [ -s "$BK/data-before-stop/id_ed25519" ] && [ -s "$BK/data-after-stop/db_v2.sqlite3" ] && ok "backup holds key pair and database (before and after the stop)" || bad "backup content"
[ -s "$BK/process-$(echo "$BEFORE_PIDS" | awk '{print $1}').argv" ] && ok "backup holds the old command lines" || bad "argv backup"
LOG="$(echo "$R5"/var/log/veestadesk-server-upgrade-*.log | tr ' ' '\n' | tail -1)"
if grep -qF "$SK" "$WORK"/*.out "$R5"/var/log/*.log; then bad "the private key appears in the output/log"; else ok "the private key never appears in any output or log"; fi
grep -q 'how to roll back by hand' "$LOG" && grep -q 'status.sh' "$LOG" && ok "summary with manual rollback and checks" || bad "summary"
[ "$(cat "$OLD/id_ed25519.pub")" = "$PK" ] && [ -f "$OLD/db_v2.sqlite3" ] && ok "old data left in place" || bad "old data removed"

echo "== the migrated layout runs with the old key (started like the units)"
SUM_BEFORE="$(sha256sum "$D/id_ed25519" | cut -d' ' -f1)"
( set -a; # shellcheck source=/dev/null
  . "$C"; set +a; cd "$D" && umask 077 && exec setsid "$R5/opt/veestadesk-server/bin/veestadesk-hbbs" -p "$HBBS_PORT" -k "$KEY" -r "$RELAY_SERVERS" $HBBS_EXTRA_ARGS >> "$WORK/new-hbbs.log" 2>&1 < /dev/null & )
( set -a; # shellcheck source=/dev/null
  . "$C"; set +a; cd "$D" && umask 077 && exec setsid "$R5/opt/veestadesk-server/bin/veestadesk-hbbr" -p "$HBBR_PORT" -k "$HBBR_KEY" $HBBR_EXTRA_ARGS >> "$WORK/new-hbbr.log" 2>&1 < /dev/null & )
wait_for 15 port_open 31116 && wait_for 15 port_open 31115 && wait_for 15 port_open 31117 && ok "new servers listen on 31115/31116/31117" || bad "new servers not listening"
wait_for 10 grep -q "Key: $PK" "$WORK/new-hbbs.log" && ok "new hbbs uses the carried-over key (Key: $PK)" || bad "new hbbs key: $(grep -m1 'Key:' "$WORK/new-hbbs.log")"
grep -q 'ALWAYS_USE_RELAY=Y' "$WORK/new-hbbs.log" && ok "ALWAYS_USE_RELAY=Y is in effect" || bad "ALWAYS_USE_RELAY not in effect"
grep -q 'Private/public key written' "$WORK/new-hbbs.log" && bad "a new key pair was generated" || ok "no new key pair was generated"
[ "$(sha256sum "$D/id_ed25519" | cut -d' ' -f1)" = "$SUM_BEFORE" ] && ok "id_ed25519 unchanged by the start" || bad "id_ed25519 changed"
grep -q 'Key:' "$WORK/new-hbbr.log" && bad "new relay checks a key (old one did not)" || ok "new relay keeps the old relay's policy (no key check)"
grep -q 'Key:' "$OLD/hbbr.out" && bad "old relay unexpectedly checked a key" || ok "(old relay indeed had no key check)"
kill_test_procs

echo "== update mode on the migrated (staged) installation"
R5B="$R5"
run_up same VEESTA_UPGRADE_ROOT="$R5B" -- --tarball "$ARCHIVE" --yes --expected-key "$PK"
[ "$RC" = 0 ] && out_has same 'mode: UPDATE' && out_has same 'nothing to update' && ok "same release: UPDATE mode, nothing to do, verified" || bad "same-release rc=$RC"
NT="$WORK/newer"; mkdir -p "$NT"; cp -a "$REL" "$NT/"; printf 'x' >> "$NT/$(basename "$REL")/bin/veestadesk-utils"
tar -C "$NT" -czf "$WORK/$NAME" "$(basename "$REL")"
run_up update VEESTA_UPGRADE_ROOT="$R5B" -- --tarball "$WORK/$NAME" --yes --expected-key "$PK"
[ "$RC" = 0 ] && ok "update with changed binaries succeeded" || { bad "update rc=$RC"; tail -20 "$WORK/update.out"; }
check_out "deploy/update.sh was run" update 'deploy/update.sh'
[ -f "$R5B/opt/veestadesk-server/bin/veestadesk-utils.previous" ] && ok "previous binaries kept" || bad "no .previous"
cmp -s "$NT/$(basename "$REL")/bin/veestadesk-utils" "$R5B/opt/veestadesk-server/bin/veestadesk-utils" && ok "new binary installed" || bad "binary not replaced"
ls "$R5B"/var/backups/veestadesk-server/*.tar.gz >/dev/null 2>&1 && ok "update.sh backup written (staged)" || bad "no update backup"
[ ! -e /var/backups/veestadesk-server ] && ok "nothing written to the real /var/backups" || bad "/var/backups/veestadesk-server was written"
R6="$(newroot)"; mkdir -p "$R6/opt/veestadesk-server/bin"; cp "$REL/bin/"* "$R6/opt/veestadesk-server/bin/"
run_up nokey VEESTA_UPGRADE_ROOT="$R6" -- --tarball "$WORK/$NAME" --yes --expected-key "$PK"
[ "$RC" = 1 ] && out_has nokey 'no usable key pair' && ok "installed but without key pair: refused (would generate a new key)" || bad "nokey rc=$RC"

echo "== other key settings of the old server"
start_old >/dev/null
pkill -x hbbs; sleep 1
(cd "$OLD" && exec setsid "$BIN/hbbs" -p 31116 -k "$SK" >> "$OLD/hbbs.out" 2>&1 < /dev/null &); wait_for 15 port_open 31116
R7="$(newroot)"; run_up skarg VEESTA_UPGRADE_ROOT="$R7" -- --tarball "$ARCHIVE" --dry-run --expected-key "$PK"
check_out "private key given with -k is masked and treated as the own key" skarg '-k <private key, hidden>'
check_out "... mapped to KEY=_" skarg 'KEY=_ '
grep -qF "$SK" "$WORK/skarg.out" && bad "private key printed" || ok "private key from the command line not printed"
pkill -x hbbs; sleep 1
(cd "$OLD" && exec setsid "$BIN/hbbs" -p 31116 -k "" >> "$OLD/hbbs.out" 2>&1 < /dev/null &); wait_for 15 port_open 31116
R7="$(newroot)"; run_up emptyk VEESTA_UPGRADE_ROOT="$R7" -- --tarball "$ARCHIVE" --dry-run --expected-key "$PK"
check_out "hbbs -k '' (no key check) is kept as KEY= (not tightened)" emptyk 'old hbbs ran with an EMPTY key'
check_out "... and hbbr (no key) then needs no drop-in" emptyk 'old hbbr used the same key setting'
kill_test_procs

echo "== unsupported supervisor"
cp "$(command -v bash)" "$WORK/bin/supervisord"
mkdir -p "$OLD"; (cd "$OLD" && setsid "$WORK/bin/supervisord" -c "\"$BIN/hbbs\" -p 31116 >> \"$OLD/hbbs.out\" 2>&1; :" < /dev/null > /dev/null 2>&1 &)
wait_for 15 port_open 31116
R8="$(newroot)"; run_up superv VEESTA_UPGRADE_ROOT="$R8" -- --tarball "$ARCHIVE" --dry-run --expected-key "$PK"
[ "$RC" = 1 ] && out_has superv "supervised by 'supervisord'" && ok "process under supervisord is refused (it would be restarted)" || bad "supervisor rc=$RC"
pkill -f "$WORK/bin/supervisord"; kill_test_procs

echo "== Docker"
if docker info >/dev/null 2>&1; then
  DOCKER_USED=1
  IMG="$WORK/img"; mkdir -p "$IMG"; cp "$BIN/hbbs" "$BIN/hbbr" "$IMG/"
  printf 'FROM scratch\nCOPY hbbs hbbr /usr/bin/\nWORKDIR /root\n' > "$IMG/Dockerfile"
  docker build -q -t rustdesk/rustdesk-server:veesta-test "$IMG" >/dev/null && ok "test image built locally (FROM scratch)" || bad "docker build"
  VOL="$WORK/docker-data"; mkdir -p "$VOL"; printf '%s' "$SK" > "$VOL/id_ed25519"; printf '%s' "$PK" > "$VOL/id_ed25519.pub"
  sqlite3 "$VOL/db_v2.sqlite3" "create table upgrade_marker(x); insert into upgrade_marker values('docker');"
  docker run -d --name vt-hbbs --net=host --restart unless-stopped -v "$VOL:/root" rustdesk/rustdesk-server:veesta-test hbbs -p 31126 -k _ >/dev/null
  docker run -d --name vt-hbbr --net=host --restart always -v "$VOL:/root" rustdesk/rustdesk-server:veesta-test hbbr -p 31127 -k _ >/dev/null
  wait_for 15 port_open 31126 && wait_for 15 port_open 31127 && ok "old containers vt-hbbs/vt-hbbr listen on 31126/31127" || bad "containers not listening"
  R9="$(newroot)"; run_up ddetect VEESTA_UPGRADE_ROOT="$R9" -- --tarball "$ARCHIVE" --dry-run --expected-key "$PK"
  check_out "container processes detected" ddetect 'hbbs .*managed-by=docker \(container [0-9a-f]{12}\)'
  check_out "container restart policy and mount reported" ddetect "container vt-hbbs .*restart=unless-stopped network=host mounts=\[$VOL:/root\]"
  check_out "key pair in the mounted directory matched" ddetect "key pair in $VOL: public key $(rx "$PK") \(matches"
  check_out "plan: docker stop" ddetect 'stop the old server: .*docker stop vt-hbbs;'
  check_out "plan: docker update --restart=no" ddetect 'docker update --restart=no vt-hbbs \(was unless-stopped\)'
  check_out "-k _ maps to KEY=_ without drop-in" ddetect 'old hbbr used the same key setting'
  R9="$(newroot)"; run_up dfail VEESTA_UPGRADE_ROOT="$R9" VEESTA_UPGRADE_TEST_FAIL_AT=disable -- --tarball "$ARCHIVE" --yes --expected-key "$PK"
  [ "$RC" = 1 ] && out_has dfail 'ROLLING BACK' && ok "failure after disabling: rolled back" || bad "docker rollback rc=$RC"
  [ "$(docker inspect -f '{{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' vt-hbbs)" = "running unless-stopped" ] && ok "vt-hbbs running again with restart=unless-stopped" || bad "vt-hbbs: $(docker inspect -f '{{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' vt-hbbs)"
  [ "$(docker inspect -f '{{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' vt-hbbr)" = "running always" ] && ok "vt-hbbr running again with restart=always" || bad "vt-hbbr state"
  wait_for 15 port_open 31126 && ok "old container server listens again" || bad "container port"
  R10="$(newroot)"; run_up dmig VEESTA_UPGRADE_ROOT="$R10" -- --tarball "$ARCHIVE" --yes --expected-key "$PK"
  [ "$RC" = 0 ] && ok "migration from Docker succeeded" || { bad "docker migration rc=$RC"; tail -25 "$WORK/dmig.out"; }
  [ "$(docker inspect -f '{{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' vt-hbbs)" = "exited no" ] && ok "vt-hbbs stopped and restart=no (container kept)" || bad "vt-hbbs after: $(docker inspect -f '{{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' vt-hbbs)"
  [ "$(docker inspect -f '{{.State.Status}} {{.HostConfig.RestartPolicy.Name}}' vt-hbbr)" = "exited no" ] && ok "vt-hbbr stopped and restart=no (container kept)" || bad "vt-hbbr after"
  D10="$R10/var/lib/veestadesk-server"
  [ "$(tail -c 32 < <(base64 -d "$D10/id_ed25519") | base64 -w0)" = "$PK" ] && ok "key copied out of the container (docker cp)" || bad "docker key"
  [ "$(sqlite3 "$D10/db_v2.sqlite3" 'select x from upgrade_marker')" = docker ] && ok "database copied out of the container" || bad "docker db"
  grep -qx 'HBBS_PORT=31126' "$R10/etc/veestadesk-server/veestadesk-server.conf" && grep -qx 'HBBR_PORT=31127' "$R10/etc/veestadesk-server/veestadesk-server.conf" && ok "container ports carried over" || bad "docker ports"
  [ ! -e "$R10/etc/systemd/system/veestadesk-hbbr.service.d" ] && ok "no drop-in when both used -k _" || bad "unexpected drop-in"
  check_out "manual rollback names docker commands" dmig 'docker update --restart=unless-stopped vt-hbbs'
  docker rm -f vt-hbbs vt-hbbr >/dev/null
  # Key only inside the container (no volume).
  docker run -d --name vt-hbbs2 --net=host rustdesk/rustdesk-server:veesta-test hbbs -p 31126 >/dev/null
  wait_for 15 port_open 31126; sleep 1
  docker cp vt-hbbs2:/root/id_ed25519.pub "$WORK/c.pub" >/dev/null 2>&1; CPK="$(cat "$WORK/c.pub" 2>/dev/null)"
  R11="$(newroot)"; run_up dnovol VEESTA_UPGRADE_ROOT="$R11" -- --tarball "$ARCHIVE" --yes --expected-key "$CPK"
  [ "$RC" = 0 ] && [ "$(tail -c 32 < <(base64 -d "$R11/var/lib/veestadesk-server/id_ed25519") | base64 -w0)" = "$CPK" ] && ok "key that lived only inside a container (no volume) migrated" || bad "no-volume migration rc=$RC"
  check_out "no old hbbr: relay gets the hbbs key policy (stated in plan)" dnovol 'no old hbbr was found'
  docker rm -f vt-hbbs2 >/dev/null
else
  echo "  SKIP  Docker daemon not reachable: Docker scenarios not run"
  RESULTS+=("SKIP  Docker scenarios (no Docker daemon)")
fi

echo "== static checks"
bash -n "$UP" && ok "bash -n server-upgrade.sh" || bad "bash -n"
if command -v shellcheck >/dev/null; then
  shellcheck "$UP" && ok "shellcheck server-upgrade.sh" || bad "shellcheck server-upgrade.sh"
else echo "  SKIP  shellcheck not installed"; fi
[ -n "$(old_pids)" ] && bad "test processes left running" || ok "no test process left running"

summary "server upgrade script tests"
