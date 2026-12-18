#!/usr/bin/env bash
# Exercise the Veesta Desk Server deployment scripts from the release archive
# on this machine: install -> configure -> run as the service user -> backup
# -> update (same binaries) -> uninstall --purge.
#
# systemd is used when it is running. Without it (containers) the scripts
# still install everything; this test then starts the two servers exactly the
# way the unit files do (same user, working directory, umask and arguments)
# so the installed layout is still proven to work.
#   sudo test-server-deploy.sh [ARCHIVE]
set -uo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
[ "$(id -u)" -eq 0 ] || die "run as root"
ARCHIVE="${1:-$(ls "$ARTIFACTS_DIR"/server/linux/veestadesk-server-*-linux-x86_64.tar.gz 2>/dev/null | head -1)}"
[ -f "$ARCHIVE" ] || die "release archive not found (run scripts/release/package-server.sh)"
if [ -e /opt/veestadesk-server ] || [ -e /etc/veestadesk-server ] || getent passwd veestadesk >/dev/null; then
  die "Veesta Desk Server (or its user) already exists on this machine; refusing to overwrite it"
fi
WORK="$(mktemp -d /tmp/veesta-deploy-test.XXXXXX)"
P=/opt/veestadesk-server
cleanup() { kill "${P1:-}" "${P2:-}" 2>/dev/null; wait 2>/dev/null; rm -rf "$WORK" /var/backups/veestadesk-server; }
trap cleanup EXIT
tar -xzf "$ARCHIVE" -C "$WORK"; REL="$(echo "$WORK"/veestadesk-server-*)"
SYSTEMD=0; [ -d /run/systemd/system ] && SYSTEMD=1
echo "== archive: $(basename "$ARCHIVE")   systemd running: $SYSTEMD"

echo "== install"
"$REL/deploy/install.sh" > "$WORK/install.log" 2>&1 && ok "install.sh succeeded" || { bad "install.sh failed"; cat "$WORK/install.log"; }
for b in veestadesk-hbbs veestadesk-hbbr veestadesk-utils; do [ -x "$P/bin/$b" ] && ok "$P/bin/$b installed" || bad "$P/bin/$b missing"; done
getent passwd veestadesk >/dev/null && ok "service user veestadesk exists" || bad "service user missing"
[ "$(getent passwd veestadesk | cut -d: -f7)" = "/usr/sbin/nologin" ] && ok "service user has no login shell" || bad "service user shell"
[ "$(stat -c '%U:%G %a' /var/lib/veestadesk-server)" = "veestadesk:veestadesk 750" ] && ok "/var/lib/veestadesk-server is veestadesk:veestadesk 0750" || bad "data dir: $(stat -c '%U:%G %a' /var/lib/veestadesk-server)"
[ "$(stat -c '%U:%G %a' /var/log/veestadesk-server)" = "veestadesk:veestadesk 750" ] && ok "/var/log/veestadesk-server is veestadesk:veestadesk 0750" || bad "log dir"
[ "$(stat -c '%U:%G %a' /etc/veestadesk-server/veestadesk-server.conf)" = "root:veestadesk 640" ] && ok "configuration file is root:veestadesk 0640" || bad "conf: $(stat -c '%U:%G %a' /etc/veestadesk-server/veestadesk-server.conf)"
for u in veestadesk-hbbs.service veestadesk-hbbr.service; do [ -f "/etc/systemd/system/$u" ] && ok "unit $u installed" || bad "unit $u missing"; done
if command -v systemd-analyze >/dev/null; then
  if systemd-analyze verify /etc/systemd/system/veestadesk-hbbs.service /etc/systemd/system/veestadesk-hbbr.service 2>&1 | grep -v '^$' | grep -q .; then
    bad "systemd-analyze verify reported problems"; systemd-analyze verify /etc/systemd/system/veestadesk-hbb?.service 2>&1 | head -5
  else ok "systemd-analyze verify: both units are valid"; fi
fi

echo "== configure"
ADDR="$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')"; ADDR="${ADDR:-127.0.0.1}"
"$P/deploy/configure.sh" --relay "$ADDR" --no-restart > "$WORK/configure.log" 2>&1 && ok "configure.sh --relay accepted" || bad "configure.sh failed"
grep -q "^RELAY_SERVERS=$ADDR$" /etc/veestadesk-server/veestadesk-server.conf && ok "configuration file updated" || bad "configuration not updated"
"$P/deploy/configure.sh" --key "" > /dev/null 2>&1 && bad "configure.sh accepted an empty key" || ok "configure.sh refuses an empty key"
"$P/deploy/configure.sh" --hbbs-port 99999 > /dev/null 2>&1 && bad "configure.sh accepted an invalid port" || ok "configure.sh refuses an invalid port"

echo "== run as the service user"
if [ "$SYSTEMD" -eq 1 ]; then
  "$P/deploy/start.sh" > "$WORK/start.log" 2>&1 && ok "start.sh" || bad "start.sh"
else
  # Same user, directory, umask and arguments as the unit files.
  set -a; . /etc/veestadesk-server/veestadesk-server.conf; set +a
  RUNAS=(setpriv --reuid=veestadesk --regid=veestadesk --init-groups)
  (cd /var/lib/veestadesk-server && umask 077 && exec "${RUNAS[@]}" "$P/bin/veestadesk-hbbs" -p "$HBBS_PORT" -k "$KEY" -r "$RELAY_SERVERS" >> /var/log/veestadesk-server/hbbs.log 2>> /var/log/veestadesk-server/hbbs.error) & P1=$!
  wait_for 15 test -s /var/lib/veestadesk-server/id_ed25519.pub
  (cd /var/lib/veestadesk-server && umask 077 && exec "${RUNAS[@]}" "$P/bin/veestadesk-hbbr" -p "$HBBR_PORT" -k "$KEY" >> /var/log/veestadesk-server/hbbr.log 2>> /var/log/veestadesk-server/hbbr.error) & P2=$!
fi
for p in 21114 21115 21116 21117 21118 21119; do wait_for 15 port_open "$p" && ok "port $p listening" || bad "port $p listening"; done
[ "$(stat -c '%U %a' /var/lib/veestadesk-server/id_ed25519 2>/dev/null)" = "veestadesk 600" ] && ok "private key is owned by veestadesk, mode 0600" || bad "private key: $(stat -c '%U %a' /var/lib/veestadesk-server/id_ed25519 2>/dev/null)"
if pgrep -u veestadesk -f veestadesk-hbbs >/dev/null && ! pgrep -u root -f "$P/bin/veestadesk-hbb" >/dev/null; then ok "servers run as the unprivileged user, not as root"; else bad "servers are not running as veestadesk"; fi
"$P/deploy/status.sh" > "$WORK/status.log" 2>&1; grep -q "server public key:" "$WORK/status.log" && ok "status.sh reports versions and the public key" || bad "status.sh"
"$P/deploy/configure.sh" --show > "$WORK/show.log" 2>&1; grep -q "Key = $(cat /var/lib/veestadesk-server/id_ed25519.pub)" "$WORK/show.log" && ok "configure.sh --show prints the client settings" || bad "configure.sh --show"
"$P/deploy/logs.sh" -n 5 hbbs > "$WORK/logs.log" 2>&1 && grep -q "Start\|Listening\|Key:" "$WORK/logs.log" && ok "logs.sh shows the service log" || bad "logs.sh"

echo "== client update files"
UB="$WORK/ub"; mkdir -p "$UB/updates/releases/tag/9.9.9" "$UB/updates/releases/download/9.9.9"
printf '{"version":"9.9.9","url":"http://127.0.0.1:21114/updates/releases/tag/9.9.9"}\n' > "$UB/updates/latest.json"
echo '<html>9.9.9</html>' > "$UB/updates/releases/tag/9.9.9/index.html"
echo '{}' > "$UB/updates/releases/download/9.9.9/veestadesk-update.json"
echo 'sig' > "$UB/updates/releases/download/9.9.9/veestadesk-update.json.sig"
head -c 3000000 /dev/urandom > "$UB/updates/releases/download/9.9.9/veestadesk-9.9.9-x86_64.msi"
tar -C "$UB" -czf "$WORK/updates-bundle.tar.gz" updates
"$P/deploy/publish-update.sh" "$WORK/updates-bundle.tar.gz" > "$WORK/publish.log" 2>&1 && ok "publish-update.sh published a bundle" || { bad "publish-update.sh failed"; cat "$WORK/publish.log"; }
[ "$(stat -c '%U %a' /var/lib/veestadesk-server/updates/latest.json 2>/dev/null)" = "veestadesk 644" ] && ok "update files are owned by veestadesk, mode 0644" || bad "update files: $(stat -c '%U %a' /var/lib/veestadesk-server/updates/latest.json 2>/dev/null)"
curl -fsS http://127.0.0.1:21114/updates/latest.json 2>/dev/null | grep -q '"9.9.9"' && ok "hbbs serves latest.json on TCP 21114" || bad "latest.json not served on 21114"
curl -fsS -r 1000-1999 -o "$WORK/part" http://127.0.0.1:21114/updates/releases/download/9.9.9/veestadesk-9.9.9-x86_64.msi 2>/dev/null
cmp -s "$WORK/part" <(tail -c +1001 "$UB/updates/releases/download/9.9.9/veestadesk-9.9.9-x86_64.msi" | head -c 1000) && ok "ranged download of an installer" || bad "ranged download"
[ "$(curl -s -o /dev/null -w '%{http_code}' --path-as-is http://127.0.0.1:21114/updates/../id_ed25519)" = 404 ] && ok "path traversal on 21114 is refused" || bad "path traversal on 21114"
"$P/deploy/publish-update.sh" "$WORK/updates-bundle.tar.gz" > /dev/null 2>&1 && bad "publish-update.sh overwrote a published version" || ok "publish-update.sh refuses to overwrite a published version"
"$P/deploy/publish-update.sh" --list 2>&1 | grep -q "9\.9\.9 .*LATEST" && ok "publish-update.sh --list shows the release" || bad "publish-update.sh --list"

echo "== backup"
"$P/deploy/backup.sh" > "$WORK/backup.log" 2>&1 && ok "backup.sh succeeded" || { bad "backup.sh failed"; cat "$WORK/backup.log"; }
BK="$(ls /var/backups/veestadesk-server/*.tar.gz 2>/dev/null | head -1)"
if [ -f "$BK" ]; then
  [ "$(stat -c %a "$BK")" = "600" ] && ok "backup archive is mode 0600" || bad "backup mode $(stat -c %a "$BK")"
  L="$(tar -tzf "$BK")"
  for f in etc/veestadesk-server.conf data/id_ed25519 data/id_ed25519.pub data/db_v2.sqlite3; do grep -q "veestadesk-server-backup/$f$" <<<"$L" && ok "backup contains $f" || bad "backup lacks $f"; done
  grep -q "veestadesk-server-backup/data/updates" <<<"$L" && bad "backup includes the client update files" || ok "backup leaves out the client update files (data/updates)"
else bad "no backup archive"; fi

echo "== update (same release, exercises the replace path)"
if [ "$SYSTEMD" -eq 1 ]; then
  "$REL/deploy/update.sh" > "$WORK/update.log" 2>&1 && ok "update.sh succeeded" || { bad "update.sh failed"; tail -5 "$WORK/update.log"; }
else
  kill "$P1" "$P2" 2>/dev/null; wait 2>/dev/null
  "$REL/deploy/update.sh" > "$WORK/update.log" 2>&1 && ok "update.sh replaced the binaries" || { bad "update.sh failed"; tail -5 "$WORK/update.log"; }
fi
[ -f "$P/bin/veestadesk-hbbs.previous" ] && ok "previous binaries kept for rollback" || bad "no .previous binaries"
cmp -s "$REL/bin/veestadesk-hbbs" "$P/bin/veestadesk-hbbs" && ok "installed binary matches the release" || bad "installed binary differs"

echo "== uninstall"
[ "$SYSTEMD" -eq 1 ] && "$P/deploy/stop.sh" >/dev/null 2>&1
cp "$P/deploy/uninstall.sh" "$P/deploy/common.sh" "$WORK/"
"$P/deploy/uninstall.sh" > "$WORK/uninstall.log" 2>&1 && ok "uninstall.sh succeeded" || bad "uninstall.sh failed"
[ ! -e "$P" ] && [ ! -e /etc/systemd/system/veestadesk-hbbs.service ] && ok "software and units removed" || bad "software or units left behind"
[ -f /etc/veestadesk-server/veestadesk-server.conf ] && [ -f /var/lib/veestadesk-server/id_ed25519 ] && ok "configuration and key kept without --purge" || bad "data was removed without --purge"
"$WORK/uninstall.sh" --purge > "$WORK/purge.log" 2>&1 && ok "uninstall.sh --purge succeeded" || bad "purge failed"
[ ! -e /etc/veestadesk-server ] && [ ! -e /var/lib/veestadesk-server ] && [ ! -e /var/log/veestadesk-server ] && ! getent passwd veestadesk >/dev/null && ok "configuration, data, logs and the service user removed" || bad "purge left something behind"
mkdir -p "$VEESTA_ROOT/reports/logs"; printf '%s\n' "systemd running: $SYSTEMD" "${RESULTS[@]}" > "$VEESTA_ROOT/reports/logs/server-deploy-results.txt"
summary "server deployment tests"
