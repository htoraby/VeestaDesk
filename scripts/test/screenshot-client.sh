#!/usr/bin/env bash
# Run the built Veesta Desk client on a virtual display and capture
# screenshots that show the product branding: main window, Settings,
# Network and About, in English and Persian.
#   screenshot-client.sh [--bundle DIR] [--out DIR]
# Default bundle: the Flutter build output of the client checkout.
# Uses a throw-away HOME that points the client at 127.0.0.1, so that a test
# run never registers with the compiled-in company server.
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
BUNDLE="$CLIENT_DIR/flutter/build/linux/x64/release/bundle"; OUT="$VEESTA_ROOT/reports/screenshots"
while [ $# -gt 0 ]; do case "$1" in --bundle) BUNDLE="$2"; shift ;; --out) OUT="$2"; shift ;; *) die "unknown option $1" ;; esac; shift; done
[ -x "$BUNDLE/veestadesk" ] || die "client bundle not found: $BUNDLE"
if [ "$(id -u)" -eq 0 ] && [ -S /tmp/VeestaDesk-0/ipc ]; then die "another Veesta Desk instance of this user is running"; fi
for t in Xvfb xdotool import convert dbus-run-session; do command -v "$t" >/dev/null || die "missing tool: $t"; done
mkdir -p "$OUT"
DISP=:95
Xvfb $DISP -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & XPID=$!
trap 'kill ${APP:-} $XPID 2>/dev/null; pkill -f "$BUNDLE/veestadesk" 2>/dev/null; rm -rf "$WORK"' EXIT
sleep 2
shot() { DISPLAY=$DISP import -window root "$WORK/full.png" && convert "$WORK/full.png" -crop 800x600+240+100 +repage "$OUT/$1"; ok "captured $1"; }
click() { DISPLAY=$DISP xdotool mousemove "$1" "$2" click 1; sleep 3; }

for lang in en fa; do
  WORK="$(mktemp -d /tmp/veesta-shot.XXXXXX)"; mkdir -p "$WORK/home/.config/veestadesk" "$WORK/run"
  printf "[options]\ncustom-rendezvous-server = '127.0.0.1'\n" > "$WORK/home/.config/veestadesk/VeestaDesk2.toml"
  [ "$lang" = en ] || printf "[options]\nlang = '%s'\n" "$lang" > "$WORK/home/.config/veestadesk/VeestaDesk_local.toml"
  HOME="$WORK/home" DISPLAY=$DISP LIBGL_ALWAYS_SOFTWARE=1 XDG_RUNTIME_DIR="$WORK/run" \
    dbus-run-session -- "$BUNDLE/veestadesk" > "$WORK/app.log" 2>&1 & APP=$!
  wait_for 40 sh -c "DISPLAY=$DISP xdotool search --name '^Veesta Desk\$' >/dev/null 2>&1" && ok "[$lang] main window titled 'Veesta Desk'" || bad "[$lang] main window not found"
  sleep 6
  shot "client-main-$lang.png"
  # The window is 800x600 at (240,100). The layout is the same for every
  # language (the application does not mirror it for right-to-left text).
  MENU_X=944; NAV_X=310
  click "$MENU_X" 115;  shot "client-settings-$lang.png"
  click "$NAV_X" 305;   shot "client-network-$lang.png"
  click "$NAV_X" 389;   shot "client-about-$lang.png"   # no Account entry without an API server
  kill "$APP" 2>/dev/null; pkill -f "$BUNDLE/veestadesk" 2>/dev/null; sleep 2
  [ "$(id -u)" -eq 0 ] && rm -rf /tmp/VeestaDesk-0
  rm -rf "$WORK"
done
summary "screenshots"
