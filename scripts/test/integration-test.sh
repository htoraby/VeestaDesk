#!/usr/bin/env bash
# Client <-> server integration test for Veesta Desk.
#
# Runs, on this machine and without any external service:
#   * an isolated Veesta Desk Server (veestadesk-hbbs + veestadesk-hbbr) with a
#     freshly generated key pair,
#   * a "host" client (root, virtual display :91) registered with that server,
#   * a "controller" client (separate unix user, virtual display :92) that
#     opens remote sessions to the host by ID and password,
# and checks registration, a direct encrypted session, remote input, a relayed
# session, rejection of a wrong password, rejection of a wrong server key and
# changing the ID and the compiled-in default server.
#
# The relay server treats loopback connections as its admin console, so the
# test uses this machine's non-loopback address.
#
#   sudo scripts/test/integration-test.sh [--keep] [--deb FILE]
# Needs root, Xvfb, xdotool, ImageMagick, dbus-run-session and the client
# package (installed from --deb / artifacts if not installed yet).
# Evidence (screenshots, logs) is written to reports/evidence/integration/.
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
KEEP=0; DEB=""
while [ $# -gt 0 ]; do case "$1" in --keep) KEEP=1 ;; --deb) DEB="$2"; shift ;; *) die "unknown option $1" ;; esac; shift; done
[ "$(id -u)" -eq 0 ] || die "run as root"
for t in Xvfb xdotool import convert dbus-run-session setpriv ss; do command -v "$t" >/dev/null || die "missing tool: $t"; done

WORK=/tmp/veesta-it
EVID="$VEESTA_ROOT/reports/evidence/integration"
PW='Veesta-Test-2026'
CUSER=veestatest
BIN="$(server_bin_dir)" || die "server binaries not found"
ADDR="$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')"
[ -n "$ADDR" ] || ADDR="$(ip -4 -o addr show scope global | awk '{print $4}' | cut -d/ -f1 | head -1)"
[ -n "$ADDR" ] || die "no non-loopback IPv4 address found"

if pgrep -f 'veestadesk --(server|service)' >/dev/null; then die "a Veesta Desk service is already running on this machine; refusing to interfere"; fi
if ! command -v veestadesk >/dev/null; then
  [ -n "$DEB" ] || DEB="$(ls "$ARTIFACTS_DIR"/client/linux/veestadesk-*.deb "$CLIENT_DIR"/veestadesk-*.deb 2>/dev/null | head -1)"
  [ -f "$DEB" ] || die "veestadesk is not installed and no .deb was found"
  log "installing $DEB"; dpkg -i "$DEB" >/dev/null 2>&1 || die "dpkg -i failed"
fi
echo "== client: $(veestadesk --version)   server: $("$BIN/veestadesk-hbbs" --version)   address: $ADDR"

stop_controller() { pkill -u "$CUSER" -f veestadesk 2>/dev/null; sleep 1; pkill -9 -u "$CUSER" -f veestadesk 2>/dev/null; rm -rf "/tmp/VeestaDesk-$(id -u "$CUSER")" 2>/dev/null; true; }
cleanup() {
  stop_controller
  pkill -f 'veestadesk --server' 2>/dev/null; pkill -f 'veestadesk --tray' 2>/dev/null
  kill "${HBBS_PID:-}" "${HBBR_PID:-}" "${X91:-}" "${X92:-}" 2>/dev/null
  sleep 1; rm -rf /tmp/VeestaDesk-0 2>/dev/null
  [ "$KEEP" -eq 1 ] || rm -rf "$WORK"
}
trap cleanup EXIT
rm -rf "$WORK" /tmp/VeestaDesk-0 "$EVID"; mkdir -p "$WORK/server" "$WORK/host/run" "$EVID"
id "$CUSER" >/dev/null 2>&1 || useradd -m -s /bin/bash "$CUSER"
CHOME="$(getent passwd "$CUSER" | cut -d: -f6)"

# ---------------------------------------------------------------- server ----
echo "== 1. server"
(cd "$WORK/server" && umask 077 && exec "$BIN/veestadesk-hbbs" -r "$ADDR" -k _ > hbbs.log 2>&1) & HBBS_PID=$!
wait_for 15 test -s "$WORK/server/id_ed25519.pub" || die "server did not create its key"
(cd "$WORK/server" && umask 077 && exec "$BIN/veestadesk-hbbr" -k _ > hbbr.log 2>&1) & HBBR_PID=$!
KEY="$(cat "$WORK/server/id_ed25519.pub")"
wait_for 10 port_open 21116 && wait_for 10 port_open 21117 && ok "ID server and relay server are listening" || bad "servers listening"

# ------------------------------------------------------------------ host ----
echo "== 2. host client"
Xvfb :91 -screen 0 1024x768x24 -nolisten tcp >"$WORK/xvfb91.log" 2>&1 & X91=$!
Xvfb :92 -screen 0 1280x800x24 -nolisten tcp -ac >"$WORK/xvfb92.log" 2>&1 & X92=$!
sleep 2
convert -size 1024x768 gradient:'#c81e8c'-'#1e90c8' -gravity center -pointsize 60 -fill white -font DejaVu-Sans-Bold \
        -annotate 0 "VEESTA DESK HOST\nremote desktop test" "$WORK/pattern.png"
DISPLAY=:91 display -window root "$WORK/pattern.png"
HOST_ENV=(env HOME="$WORK/host" DISPLAY=:91 LIBGL_ALWAYS_SOFTWARE=1 XDG_RUNTIME_DIR="$WORK/host/run")
# Point the host at the test server before it starts, so that it never tries
# the compiled-in company server; the --option calls below then exercise the CLI.
mkdir -p "$WORK/host/.config/veestadesk"
printf "[options]\ncustom-rendezvous-server = '%s'\nrelay-server = '%s'\nkey = '%s'\n" "$ADDR" "$ADDR" "$KEY" > "$WORK/host/.config/veestadesk/VeestaDesk2.toml"
"${HOST_ENV[@]}" dbus-run-session -- veestadesk --server >"$WORK/host-server.log" 2>&1 &
wait_for 20 test -S /tmp/VeestaDesk-0/ipc || bad "host IPC socket"
sleep 2
"${HOST_ENV[@]}" veestadesk --option custom-rendezvous-server "$ADDR"
"${HOST_ENV[@]}" veestadesk --option relay-server "$ADDR"
"${HOST_ENV[@]}" veestadesk --option key "$KEY"
expect_out "permanent password set through the CLI" 'Done!' "${HOST_ENV[@]}" veestadesk --password "$PW"
ID="$("${HOST_ENV[@]}" veestadesk --get-id | tr -d '[:space:]')"
[[ "$ID" =~ ^[0-9]{6,}$ ]] && ok "host has an ID ($ID)" || bad "host ID ($ID)"
wait_for 40 grep -q "update_pk $ID " "$WORK/server/hbbs.log" && ok "host registered its public key with the ID server" || bad "host registration (no update_pk $ID in hbbs log)"
wait_for 10 grep -q 'key_confirmed = true' "$WORK/host/.config/veestadesk/VeestaDesk.toml" && ok "host confirmed the server key" || bad "host key_confirmed"
[ -d "$WORK/host/.config/veestadesk" ] && [ ! -e "$WORK/host/.config/rustdesk" ] && ok "configuration lives in ~/.config/veestadesk" || bad "configuration directory"

# ------------------------------------------------------------ controller ----
controller_config() { # key
  rm -rf "$CHOME/.config/veestadesk" "$CHOME/.local/share/logs/VeestaDesk"; mkdir -p "$CHOME/.config/veestadesk" "$CHOME/run"
  printf "id = '700800900'\n" > "$CHOME/.config/veestadesk/VeestaDesk.toml"
  [ -n "$1" ] && printf "[options]\ncustom-rendezvous-server = '%s'\nrelay-server = '%s'\nkey = '%s'\n" "$ADDR" "$ADDR" "$1" > "$CHOME/.config/veestadesk/VeestaDesk2.toml"
  chown -R "$CUSER:$CUSER" "$CHOME/.config" "$CHOME/run" "$CHOME/.local" 2>/dev/null; chmod 700 "$CHOME/run"
}
controller_run() { # logname args...
  local name="$1"; shift
  setpriv --reuid="$CUSER" --regid="$CUSER" --init-groups env HOME="$CHOME" USER="$CUSER" DISPLAY=:92 \
     LIBGL_ALWAYS_SOFTWARE=1 XDG_RUNTIME_DIR="$CHOME/run" dbus-run-session -- veestadesk "$@" >"$WORK/$name.log" 2>&1 &
}
clog() { cat "$CHOME"/.local/share/logs/VeestaDesk/*/*.log "$CHOME"/.local/share/logs/VeestaDesk/*.log 2>/dev/null; }
# grep on a file, not on a pipe: with pipefail a `grep -q` that exits early would fail the pipeline.
clog_has() { clog > "$WORK/clog.txt"; grep -Eqi -- "$1" "$WORK/clog.txt"; }
host_videos() { cat "$WORK"/host/.local/share/logs/VeestaDesk/server/*.log 2>/dev/null | grep -c "new video service" || true; }
avg() { convert "$1" -crop "$2" +repage -resize 1x1\! -format '%[fx:int(255*r)] %[fx:int(255*g)] %[fx:int(255*b)]' info:; }
near() { # "r g b" "r g b" tolerance
  local a=($1) b=($2) t="$3" i d
  for i in 0 1 2; do d=$(( a[i] - b[i] )); [ "${d#-}" -le "$t" ] || return 1; done
}
session_shows_host() { # screenshot
  # Compare the centre of the remote view with the same part of the host screen,
  # and require the host's top-to-bottom colour gradient to be visible.
  local c h top bot
  c="$(avg "$1" 600x400+340+200)"; h="$(avg "$WORK/host-screen.png" 658x439+221+138)"
  top=($(avg "$1" 600x100+340+120)); bot=($(avg "$1" 600x100+340+640))
  near "$c" "$h" 40 && [ $(( top[0] - bot[0] )) -gt 40 ]
}

echo "== 3. direct session"
controller_config "$KEY"
controller_run controller-direct --connect "$ID" --password "$PW"
wait_for 40 sh -c "DISPLAY=:92 xdotool search --name 'Remote Desktop' >/dev/null 2>&1" && ok "remote desktop window opened" || bad "remote desktop window opened"
wait_for 20 sh -c "grep -q 'secure_connection ok' $CHOME/.local/share/logs/VeestaDesk/*/*.log" && ok "end-to-end encrypted channel established (secure_connection ok)" || bad "secure_connection ok not logged"
sleep 8
DISPLAY=:91 import -window root "$WORK/host-screen.png"; DISPLAY=:92 import -window root "$EVID/session-direct.png"
cp "$WORK/host-screen.png" "$EVID/host-screen.png"
session_shows_host "$EVID/session-direct.png" && ok "controller displays the host's screen (direct session)" || bad "controller does not display the host's screen (direct)"
clog_has "Hole Punched $ID" && ok "connection brokered by the ID server (hole punched)" || bad "no hole-punch record"
BEFORE="$(DISPLAY=:91 xdotool getmouselocation 2>/dev/null)"
DISPLAY=:92 xdotool mousemove 400 300; sleep 1; DISPLAY=:92 xdotool mousemove 800 600; sleep 2
AFTER="$(DISPLAY=:91 xdotool getmouselocation 2>/dev/null)"
[ -n "$AFTER" ] && [ "$BEFORE" != "$AFTER" ] && ok "remote input: controller pointer moved the host pointer (${BEFORE%% screen*} -> ${AFTER%% screen*})" || bad "remote input had no effect"
clog > "$EVID/controller-direct.log"; stop_controller

echo "== 4. relayed session"
controller_config "$KEY"
controller_run controller-relay --connect "$ID" --password "$PW" --relay
wait_for 40 sh -c "DISPLAY=:92 xdotool search --name 'Remote Desktop' >/dev/null 2>&1" && ok "remote desktop window opened (relay)" || bad "remote desktop window opened (relay)"
wait_for 30 grep -q "got paired" "$WORK/server/hbbr.log" && ok "relay server paired the two peers" || bad "relay server did not pair the peers"
sleep 10
DISPLAY=:92 import -window root "$EVID/session-relay.png"
session_shows_host "$EVID/session-relay.png" && ok "controller displays the host's screen (relayed session)" || bad "controller does not display the host's screen (relay)"
clog > "$EVID/controller-relay.log"; stop_controller

echo "== 5. wrong password is rejected"
controller_config "$KEY"
VIDEOS_BEFORE="$(host_videos)"
controller_run controller-wrongpw --connect "$ID" --password 'not-the-password'
sleep 20
DISPLAY=:92 import -window root "$EVID/session-wrong-password.png"
if session_shows_host "$EVID/session-wrong-password.png"; then bad "session opened with a wrong password"; else ok "no remote picture with a wrong password"; fi
[ "$(host_videos)" = "$VIDEOS_BEFORE" ] && ok "host did not start screen capture for the unauthenticated connection" || bad "host started screen capture despite a wrong password"
clog_has "Hole Punched $ID" && ok "the connection itself was reachable (the rejection is the password check)" || bad "connection was not even attempted"
clog > "$EVID/controller-wrong-password.log"; stop_controller

echo "== 6. wrong server key is rejected"
WRONG="$("$BIN/veestadesk-utils" genkeypair | sed -n 's/^Public Key: *//p')"
controller_config "$WRONG"
controller_run controller-wrongkey --connect "$ID" --password "$PW"
sleep 22
DISPLAY=:92 import -window root "$EVID/session-wrong-key.png"
if session_shows_host "$EVID/session-wrong-key.png"; then bad "session opened with a wrong server key"; else ok "no remote picture with a wrong server key"; fi
clog_has "Key mismatch" && ok "client reports 'Key mismatch'" || bad "no key-mismatch record in the client log"
grep -q "Authentication failed.*invalid key" "$WORK/server/hbbs.log" && ok "ID server refused the request (invalid key)" || bad "ID server did not log the refusal"
clog > "$EVID/controller-wrong-key.log"; stop_controller

echo "== 7. change ID"
NEWID="vdtest-$(date +%S)host"
OUT="$("${HOST_ENV[@]}" veestadesk --set-id "$NEWID" 2>&1 | tail -1)"
[ "$OUT" = "Done!" ] && ok "host changed its ID through the server ($ID -> $NEWID)" || bad "change ID answered: $OUT"
grep -q "id changed: $ID -> $NEWID" "$WORK/server/hbbs.log" && ok "ID server renamed the peer" || bad "ID server did not log the rename"
[ "$("${HOST_ENV[@]}" veestadesk --get-id | tr -d '[:space:]')" = "$NEWID" ] && ok "host reports the new ID" || bad "host still reports the old ID"
wait_for 40 grep -q "update_pk $NEWID " "$WORK/server/hbbs.log"; sleep 3
controller_config "$KEY"
controller_run controller-newid --connect "$NEWID" --password "$PW"
sleep 22
DISPLAY=:92 import -window root "$EVID/session-new-id.png"
if session_shows_host "$EVID/session-new-id.png"; then ok "session by the new ID shows the host screen"; else bad "no session by the new ID"; fi
stop_controller
controller_run controller-oldid --connect "$ID" --password "$PW"
sleep 15
DISPLAY=:92 import -window root "$EVID/session-old-id.png"
if session_shows_host "$EVID/session-old-id.png"; then bad "the old ID still reaches the host"; else ok "the old ID no longer reaches the host"; fi
stop_controller
# a second device (different machine UUID) must not be able to take or rename this ID
OUT="$(setpriv --reuid="$CUSER" --regid="$CUSER" --init-groups env HOME="$CHOME" veestadesk --set-id "$NEWID" 2>&1 | tail -1)"
[ "$OUT" != "Done!" ] && ok "another user cannot claim the ID from the command line ($OUT)" || bad "another user changed the ID"

echo "== 8. built-in default server"
LIB="$(dpkg -L veestadesk 2>/dev/null | grep -m1 'libveestadesk\.so$')"
if [ -f "$LIB" ] && grep -aq "vd\.veesta\.net:21116" "$LIB" && grep -aq "b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis=" "$LIB"; then ok "default ID server and its public key are compiled in"; else bad "default server/key not found in $LIB"; fi
if grep -aq "rs-ny\.rustdesk\.com\|rs-sg\.rustdesk\.com" "$LIB"; then bad "an upstream server is compiled in"; else ok "no upstream server is compiled in"; fi

cp "$WORK/server/hbbs.log" "$EVID/server-hbbs.log"; cp "$WORK/server/hbbr.log" "$EVID/server-hbbr.log"
cat "$WORK"/host/.local/share/logs/VeestaDesk/server/*.log > "$EVID/host-server.log" 2>/dev/null
# Do not keep key material or passwords in the evidence.
sed -i "s/$KEY/<server-public-key>/g; s/$PW/<password>/g" "$EVID"/*.log 2>/dev/null
printf '%s\n' "${RESULTS[@]}" > "$EVID/results.txt"
summary "integration tests"
