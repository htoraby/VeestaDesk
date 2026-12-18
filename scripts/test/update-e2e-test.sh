#!/usr/bin/env bash
# End-to-end test of the client update check against the server's update file
# service, on this machine and without touching the real server.
#
# Inside a private network + mount namespace (nothing outside it changes):
#   * the name of the built-in server (vd.veesta.net) points to 127.0.0.1,
#   * a Veesta Desk ID server runs there and serves ./updates on TCP 21114,
#   * a signed release bundle for a higher version is published into it with
#     the server's own publish-update.sh,
#   * the stock client (as built, default update settings) is started.
# Checks: the bundle is accepted, the files are served, the client asks for
# latest.json and (Flutter UI) shows the "new version" notice; a second run
# with a latest.json that points outside the release tree must show nothing.
#
# What this does NOT test: downloading and installing an update. Only the
# Windows and macOS clients install updates; that path cannot run on Linux.
#
#   sudo scripts/test/update-e2e-test.sh --bundle FILE [--client-bundle DIR]
# Needs root, unshare, Xvfb, xdotool, ImageMagick, dbus-run-session, curl.
# Evidence is written to reports/evidence/update/.
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
BUNDLE_TGZ=""; CLIENT="$CLIENT_DIR/flutter/build/linux/x64/release/bundle"
while [ $# -gt 0 ]; do case "$1" in --bundle) BUNDLE_TGZ="$2"; shift ;; --client-bundle) CLIENT="$2"; shift ;; *) die "unknown option $1" ;; esac; shift; done
[ "$(id -u)" -eq 0 ] || die "run as root"
[ -f "$BUNDLE_TGZ" ] || die "--bundle FILE (made by scripts/release/make-update-bundle.sh) is required"
[ -x "$CLIENT/veestadesk" ] || die "client bundle not found: $CLIENT"
for t in unshare Xvfb xdotool import convert dbus-run-session curl ip; do command -v "$t" >/dev/null || die "missing tool: $t"; done
BIN="$(server_bin_dir)" || die "server binaries not found"
PUBLISH="$SERVER_DIR/deploy/linux/publish-update.sh"; [ -f "$PUBLISH" ] || die "missing $PUBLISH"
HOST="$(sed -n 's/^pub const DEFAULT_ID_SERVER: &str = "\([^":]*\).*/\1/p' "$VEESTA_ROOT/hbb_common/src/branding.rs")"
[ -n "$HOST" ] || die "could not read the built-in server name"
NEWVER="$(tar -xzOf "$BUNDLE_TGZ" updates/latest.json | sed -n 's/.*\/releases\/tag\/\([0-9.]*\)".*/\1/p')"
[ -n "$NEWVER" ] || die "the bundle has no latest.json"
EVID="$VEESTA_ROOT/reports/evidence/update"; WORK="$(mktemp -d /tmp/veesta-upd.XXXXXX)"; DISP=":95"
rm -rf "$EVID"; mkdir -p "$EVID"
Xvfb $DISP -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & XPID=$!
trap 'kill $XPID 2>/dev/null; pkill -f "$CLIENT/veestadesk" 2>/dev/null; pkill -f "$WORK/srv" 2>/dev/null; rm -rf "$WORK" /tmp/VeestaDesk-0' EXIT
sleep 2
echo "== client $("$CLIENT/veestadesk" --version 2>/dev/null | tail -n 1), offered release $NEWVER, built-in server $HOST"

# one scenario = one fresh namespace; "$1" = name, "$2" = shell code run on the
# server's update directory before the client starts (to tamper with it)
scenario() {
  local name="$1" tamper="$2"; local dir="$WORK/$name"
  mkdir -p "$dir/srv" "$dir/home/.config/veestadesk" "$dir/run"
  { echo "127.0.0.1 localhost $HOST"; } > "$dir/hosts"
  printf "id = '170414324'\n" > "$dir/home/.config/veestadesk/VeestaDesk.toml"
  cat > "$dir/inner.sh" <<EOF
set -u
ip link set lo up
mount --bind "$dir/hosts" /etc/hosts
cd "$dir/srv"
"$BIN/veestadesk-hbbs" -p 21116 > "$dir/hbbs.log" 2>&1 & SRV=\$!
sleep 2
# publish with the server's own script; DESTDIR mode maps its data directory to $dir/srv
DESTDIR="$dir" DATA_DIR=/srv bash "$PUBLISH" "$BUNDLE_TGZ" > "$dir/publish.log" 2>&1; echo "publish rc=\$?" >> "$dir/publish.log"
$tamper
curl -s -o "$dir/latest.json" -w '%{http_code}\n' "http://$HOST:21114/updates/latest.json" > "$dir/http-latest.txt"
curl -s -o /dev/null -w '%{http_code} %{size_download}\n' "http://$HOST:21114/updates/releases/download/$NEWVER/veestadesk-update.json.sig" > "$dir/http-sig.txt"
HOME="$dir/home" DISPLAY=$DISP LIBGL_ALWAYS_SOFTWARE=1 XDG_RUNTIME_DIR="$dir/run" dbus-run-session -- "$CLIENT/veestadesk" > "$dir/app.log" 2>&1 & APP=\$!
sleep 40
DISPLAY=$DISP import -window root "$dir/screen.png"
kill \$APP \$SRV 2>/dev/null; pkill -f "$CLIENT/veestadesk" 2>/dev/null; sleep 2
EOF
  unshare -n -m -- bash "$dir/inner.sh"
  rm -rf /tmp/VeestaDesk-0
  convert "$dir/screen.png" -crop 800x600+240+100 +repage "$EVID/client-$name.png" 2>/dev/null
  grep -a "update files" "$dir/hbbs.log" > "$EVID/server-$name.log" 2>/dev/null
  cp "$dir/publish.log" "$EVID/publish-$name.log" 2>/dev/null
}
# the notice is a coloured card in the left panel below the password; compare that region with the plain panel colour
banner_shown() { # screenshot -> 0 if the top-left panel area differs clearly from the panel background
  local img="$1" a b
  a="$(convert "$img" -crop 120x60+40+300 +repage -resize 1x1\! -format '%[fx:int(255*r)] %[fx:int(255*g)] %[fx:int(255*b)]' info: 2>/dev/null)"
  b="$(convert "$img" -crop 60x40+10+520 +repage -resize 1x1\! -format '%[fx:int(255*r)] %[fx:int(255*g)] %[fx:int(255*b)]' info: 2>/dev/null)"
  echo "    notice area: $a   panel background: $b"
  local x=($a) y=($b) i d m=0; for i in 0 1 2; do d=$(( x[i]-y[i] )); d=${d#-}; [ "$d" -gt "$m" ] && m=$d; done
  [ "$m" -ge 25 ]
}

echo "== 1. a newer signed release is published"
scenario offered ":"
D="$WORK/offered"
grep -q "publish rc=0" "$D/publish.log" && ok "publish-update.sh accepted the signed bundle" || { bad "publish-update.sh refused the bundle"; cat "$D/publish.log"; }
[ "$(cat "$D/http-latest.txt")" = 200 ] && grep -q "/releases/tag/$NEWVER" "$D/latest.json" && ok "server answers latest.json -> $NEWVER on TCP 21114" || bad "latest.json not served ($(cat "$D/http-latest.txt"))"
grep -q "^200 " "$D/http-sig.txt" && ok "signature sidecar is served" || bad "signature sidecar not served ($(cat "$D/http-sig.txt"))"
N="$(grep -ac '"GET /updates/latest.json" 200' "$D/hbbs.log")"
[ "$N" -ge 2 ] && ok "the client asked the server for latest.json (GET, $((N-1)) request(s) besides the test's own)" || bad "no latest.json request from the client in the server log"
grep -aq '"POST ' "$D/hbbs.log" && bad "the client sent a POST" || ok "no POST: the check sends no device information"
banner_shown "$EVID/client-offered.png" && ok "client shows the new-version notice (see client-offered.png)" || bad "no new-version notice visible (see client-offered.png)"

echo "== 2. latest.json points outside the release tree"
scenario foreign "printf '{\"url\":\"http://example.invalid/updates/releases/tag/$NEWVER\"}\n' > updates/latest.json"
D="$WORK/foreign"
N="$(grep -ac '"GET /updates/latest.json" 200' "$D/hbbs.log")"
[ "$N" -ge 2 ] && ok "the client fetched the tampered latest.json" || bad "no latest.json request from the client"
banner_shown "$EVID/client-foreign.png" && bad "client offers an update from a foreign address" || ok "client ignores a release URL outside its release tree (see client-foreign.png)"

echo "== 3. latest.json offers the running version (nothing newer)"
CUR="$("$CLIENT/veestadesk" --version 2>/dev/null | tail -n 1)"
scenario same "printf '{\"url\":\"http://$HOST:21114/updates/releases/tag/$CUR\"}\n' > updates/latest.json"
banner_shown "$EVID/client-same.png" && bad "client offers an update to its own version" || ok "no notice when the published version is not newer (see client-same.png)"
summary "update e2e"
