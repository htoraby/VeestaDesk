#!/usr/bin/env bash
# Upgrade a production ID/relay server to the current Veesta Desk Server
# release, or migrate an existing RustDesk server installation to it, while
# keeping the server's key pair (shipped clients have its public key compiled
# in) and its peer database.
#
#   sudo bash server-upgrade.sh [--tarball FILE] [--yes] [--dry-run]
#                               [--expected-key KEY] [--force-key]
#                               [--keep-old-enabled] [--allow-fresh]
#
#   --tarball FILE       release archive veestadesk-server-<ver>-linux-x86_64.tar.gz.
#                        Default: such a file next to this script or in the current
#                        directory, else it is downloaded and its SHA-256 verified.
#   --yes                do not ask for confirmation
#   --dry-run            detect and print the plan, change nothing
#   --expected-key KEY   public key the carried-over key pair must have
#                        (default: the key compiled into the shipped clients)
#   --force-key          continue even if the key pair does not have that key
#   --keep-old-enabled   stop the old server but do not disable it at boot
#   --allow-fresh        allow a fresh install (new key pair!) without asking
#                        when no previous installation is found
#
# What it does:
#   1. detects what runs now (Veesta Desk Server, RustDesk server as systemd
#      services, Docker containers, pm2 or plain processes), where its key
#      pair and database are, and the options it runs with;
#   2. prints a numbered plan and asks for confirmation;
#   3. either updates an existing Veesta Desk Server (deploy/update.sh), or
#      installs it, carries the options over to
#      /etc/veestadesk-server/veestadesk-server.conf, stops the old server,
#      copies key pair and database to /var/lib/veestadesk-server, starts and
#      verifies the new services and disables the old ones at boot.
#      Nothing old is removed or uninstalled. If anything fails after the old
#      server was stopped, the new services are stopped and exactly what was
#      stopped is started again.
# It does not touch firewalls, other services or the network configuration,
# and never prints the private key.
#
# Log: /var/log/veestadesk-server-upgrade-<timestamp>.log
# Backup (migration): /root/veestadesk-server-upgrade-<timestamp>/ (mode 0700)
#
# Testing only: VEESTA_UPGRADE_ROOT=DIR stages everything below DIR (it is
# passed to the package scripts as DESTDIR), never uses systemd and does not
# start the new services. VEESTA_UPGRADE_BASE_URL overrides the download
# location, VEESTA_UPGRADE_TEST_FAIL_AT=<step> makes a step fail (test mode only).
set -Eeuo pipefail
umask 022
export LC_ALL=C

EXPECTED_KEY='b5I8qg5T2rx64RjCTC1UKl2DN3gxIxDGg2k6K0arFis='
TARBALL_NAME='veestadesk-server-1.1.16-linux-x86_64.tar.gz'
BASE_URL="${VEESTA_UPGRADE_BASE_URL:-https://github.com/htoraby/VeestaDesk/raw/claude/nifty-lovelace-qbp4uf/artifacts}"
ROOT="${VEESTA_UPGRADE_ROOT:-}"
TEST_FAIL_AT=""; [ -n "$ROOT" ] && TEST_FAIL_AT="${VEESTA_UPGRADE_TEST_FAIL_AT:-}"

PREFIX=/opt/veestadesk-server
CONF_DIR=/etc/veestadesk-server
CONF_FILE=$CONF_DIR/veestadesk-server.conf
DATA_DIR=/var/lib/veestadesk-server
LOG_DIR=/var/log/veestadesk-server
UNIT_DIR=/etc/systemd/system
SVC_USER=veestadesk
NEW_UNITS=(veestadesk-hbbs.service veestadesk-hbbr.service)
DROPIN_DIR=$UNIT_DIR/veestadesk-hbbr.service.d
DROPIN_FILE=$DROPIN_DIR/50-upgrade-key-policy.conf

TARBALL=""; YES=0; DRY=0; FORCE_KEY=0; KEEP_OLD=0; ALLOW_FRESH=0
usage() { sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
  case "$1" in
    --tarball) [ $# -ge 2 ] || { echo "--tarball needs a file" >&2; exit 2; }; TARBALL="$2"; shift ;;
    --tarball=*) TARBALL="${1#*=}" ;;
    --yes|-y) YES=1 ;;
    --dry-run|-n) DRY=1 ;;
    --expected-key) [ $# -ge 2 ] || { echo "--expected-key needs a key" >&2; exit 2; }; EXPECTED_KEY="$2"; shift ;;
    --expected-key=*) EXPECTED_KEY="${1#*=}" ;;
    --force-key) FORCE_KEY=1 ;;
    --keep-old-enabled) KEEP_OLD=1 ;;
    --allow-fresh) ALLOW_FRESH=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac; shift
done
[[ "$EXPECTED_KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]] || { echo "--expected-key does not look like an ed25519 public key (44 base64 characters)" >&2; exit 2; }

R() { printf '%s%s' "$ROOT" "$1"; }   # path on this host (below the test root in test mode)
[ -n "$ROOT" ] || [ "$(id -u)" -eq 0 ] || { echo "run as root: sudo bash $0" >&2; exit 1; }

TS="$(date -u +%Y%m%d-%H%M%S)"
LOGFILE="$(R /var/log)/veestadesk-server-upgrade-$TS.log"
mkdir -p "$(dirname "$LOGFILE")"; ( umask 077; : > "$LOGFILE" )
exec > >(tee -a "$LOGFILE") 2>&1
TEE_PID=$!
WORK="$(mktemp -d /tmp/veestadesk-upgrade.XXXXXX)"; chmod 0700 "$WORK"
BK="$(R /root)/veestadesk-server-upgrade-$TS"

say()  { printf '[upgrade] %s\n' "$*"; }
warn() { printf '[upgrade] WARNING: %s\n' "$*"; }
hdr()  { printf '\n==== %s ====\n' "$*"; }
die()  { printf '[upgrade] ERROR: %s\n' "$*"; fail_now; }
run()  { say "+ $*"; "$@"; }
test_fail_point() { if [ -n "$TEST_FAIL_AT" ] && [ "$TEST_FAIL_AT" = "$1" ]; then say "TEST: simulated failure at '$1'"; false; fi; }

[ -n "$ROOT" ] && say "TEST MODE: everything is staged below $ROOT; systemd is not used and the new services are not started"
say "Veesta Desk Server upgrade, $(date -u '+%Y-%m-%d %H:%M:%S UTC'); log: $LOGFILE"

# ---------------------------------------------------------------- helpers
# Public key embedded in an ed25519 private key file / string (libsodium
# layout: 32-byte seed followed by the 32-byte public key). This is what the
# server actually uses; id_ed25519.pub is informational. Never prints the secret.
pk_of_secret_string() {
  local raw n
  raw="$(printf '%s' "$1" | tr -d ' \r\n\t')"
  n="$(printf '%s' "$raw" | base64 -d 2>/dev/null | wc -c)" || true
  [ "$n" = 64 ] || return 1
  printf '%s' "$raw" | base64 -d 2>/dev/null | tail -c 32 | base64 -w0
}
pk_of_secret_file() { [ -r "$1" ] && pk_of_secret_string "$(cat "$1")"; }
pub_of_file() { [ -r "$1" ] && tr -d ' \r\n\t' < "$1"; }
is_secret_key_string() { pk_of_secret_string "$1" >/dev/null 2>&1; }

# Values of -k/KEY may be secret (a private key or a custom key string).
mask_key() {
  case "$1" in
    ""|"-"|"_") printf '%s' "${1:-<empty>}" ;;
    "$EXPECTED_KEY") printf '%s' "$1" ;;
    *) if is_secret_key_string "$1"; then printf '<private key, hidden>'; else printf '<custom key string, %s chars, hidden>' "${#1}"; fi ;;
  esac
}
# Printable command line with key values masked. Args: argv...
show_argv() {
  local out="" a next_is_key=0
  for a in "$@"; do
    if [ "$next_is_key" = 1 ]; then a="$(mask_key "$a")"; next_is_key=0
    else case "$a" in
      -k|--key) next_is_key=1 ;;
      --key=*) a="--key=$(mask_key "${a#--key=}")" ;;
      -k=*) a="-k=$(mask_key "${a#-k=}")" ;;
      -k?*) a="-k$(mask_key "${a#-k}")" ;;
    esac; fi
    out+="${out:+ }$a"
  done
  printf '%s' "$out"
}
show_argv_file() { local -a _v; mapfile -d '' -t _v < "$1"; show_argv "${_v[@]}"; }
# NUL-separated environ file helpers.
env_has() { grep -q "^$2=" < <(tr '\0' '\n' < "$1" 2>/dev/null); }
env_get() { tr '\0' '\n' < "$1" 2>/dev/null | sed -n "s/^$2=//p" | head -n1; }
# General-section entries of an INI/.env file as "NAME<TAB>VALUE".
ini_entries() {
  [ -r "$1" ] || return 0
  awk '/^[ \t]*\[/{exit} /^[ \t]*[#;]/{next}
       /=/{k=$0; sub(/=.*/,"",k); v=$0; sub(/^[^=]*=/,"",v);
           gsub(/^[ \t]+|[ \t]+$/,"",k); gsub(/^[ \t]+|[ \t\r]+$/,"",v);
           if (v ~ /^".*"$/ || v ~ /^\x27.*\x27$/) v=substr(v,2,length(v)-2);
           if (k!="") print k "\t" v}' "$1"
}
arg_name() { printf '%s' "$1" | tr '[:lower:]_' '[:upper:]-'; }   # as the server's arg_name()

have_systemd() { [ -z "$ROOT" ] && command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; }
have_docker()  { command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; }
port_listening() { # proto port
  local f=-ltnH; [ "$1" = udp ] && f=-lunH
  [ -n "$(ss "$f" "sport = :$2" 2>/dev/null)" ]
}
proc_alive() { [ -d "/proc/$1" ] && ! grep -q '^State:[[:space:]]*Z' "/proc/$1/status" 2>/dev/null; }   # zombies count as gone
version_of() { [ -x "$1" ] && "$1" --version 2>/dev/null | head -n1; }

# ------------------------------------------------- traps and rollback state
MODE=""; STAGE=init  # init -> prepared -> stopping -> switched -> finished
STOPPED=()          # what this script stopped, in order: unit:NAME docker:ID pm2:PID bare:PID
DISABLED=()         # what this script disabled: unit:NAME docker:ID:OLDPOLICY
NEW_ENABLED=0
cleanup() { rm -rf "$WORK"; exec 1>&- 2>&-; wait "$TEE_PID" 2>/dev/null || true; }
trap cleanup EXIT

rollback() {
  set +e; trap - ERR
  printf '\n!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n'
  say "ROLLING BACK: the new server is stopped and the old server is started again"
  if have_systemd; then
    run systemctl stop "${NEW_UNITS[@]}"
    run systemctl disable "${NEW_UNITS[@]}"
  fi
  local i e kind id
  for ((i=${#DISABLED[@]}-1; i>=0; i--)); do
    e="${DISABLED[$i]}"; kind="${e%%:*}"; id="${e#*:}"
    case "$kind" in
      unit) run systemctl enable "$id" ;;
      docker) run docker update --restart="${id#*:}" "${id%%:*}" ;;
    esac
  done
  for ((i=${#STOPPED[@]}-1; i>=0; i--)); do
    e="${STOPPED[$i]}"; kind="${e%%:*}"; id="${e#*:}"
    case "$kind" in
      unit) run systemctl start "$id" ;;
      docker) run docker start "$id" ;;
      pm2) pm2_run "$id" start "${P_PM2ID[$id]}" ;;
      bare) relaunch_bare "$id" ;;
    esac
  done
  sleep 3
  say "state after rollback:"
  for e in "${STOPPED[@]}"; do
    kind="${e%%:*}"; id="${e#*:}"
    case "$kind" in
      unit) say "  $id: $(systemctl is-active "$id" 2>/dev/null)" ;;
      docker) say "  container $id: $(docker inspect -f '{{.State.Status}}' "$id" 2>/dev/null)" ;;
      pm2|bare) say "  ${P_ROLE[$id]} (was pid $id) restarted: $(pgrep -x "${P_COMM[$id]}" | tr '\n' ' ')" ;;
    esac
  done
  say "THE UPGRADE FAILED AND WAS ROLLED BACK. Old server restarted. Backup: $BK. Log: $LOGFILE"
  say "The new package stays installed but disabled; remove it with $PREFIX/deploy/uninstall.sh if wanted."
  printf '!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n'
}
FAILING=0
fail_now() {   # common failure path for die, errors and signals
  [ "$BASHPID" = "$$" ] || exit 1          # inside $(...): let the main shell handle it
  [ "$FAILING" = 0 ] || exit 1; FAILING=1
  trap - ERR INT TERM; set +e
  case "$STAGE" in
    stopping|switched) rollback ;;
    prepared)
      if [ "$MODE" = update ]; then
        say "The update did not complete; deploy/update.sh restores the previous binaries itself when the services do not start. Check $PREFIX/deploy/status.sh."
      else
        if [ "$NEW_ENABLED" = 1 ] || have_systemd; then systemctl disable "${NEW_UNITS[@]}" >/dev/null 2>&1; fi
        say "The old server was NOT stopped and is unchanged. The new package may be partly installed (not started, not enabled at boot)."
      fi ;;
    *) say "Nothing was changed on this server." ;;
  esac
  say "log: $LOGFILE"
  exit 1
}
on_err() {
  local rc=$? line="$1" cmd="$2"
  [ "$BASHPID" = "$$" ] || exit "$rc"
  say "FAILED (exit $rc) at line $line: $cmd"
  fail_now
}
trap 'on_err "$LINENO" "$BASH_COMMAND"' ERR
trap 'on_err "$LINENO" "interrupted"' INT TERM

# --------------------------------------------------- phase 0: the release
hdr "release archive"
pick_local_tarball() {
  local d f best=""
  for d in "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" "$PWD"; do
    for f in "$d"/veestadesk-server-*-linux-x86_64.tar.gz; do [ -f "$f" ] && best="$(printf '%s\n%s\n' "$best" "$f" | sed '/^$/d' | sort -V | tail -n1)"; done
    [ -n "$best" ] && { printf '%s' "$best"; return 0; }
  done
  return 1
}
fetch() { # url dest
  if command -v curl >/dev/null 2>&1; then curl -fsSL --retry 3 -o "$2" "$1"
  elif command -v wget >/dev/null 2>&1; then wget -q -O "$2" "$1"
  else die "neither curl nor wget is installed"; fi
}
SUMS=""; VERIFIED=0
if [ -z "$TARBALL" ]; then TARBALL="$(pick_local_tarball)" || TARBALL=""; fi
if [ -n "$TARBALL" ]; then
  [ -f "$TARBALL" ] || die "tarball not found: $TARBALL"
  TARBALL="$(cd "$(dirname "$TARBALL")" && pwd)/$(basename "$TARBALL")"
  say "using local archive $TARBALL"
  for f in "$(dirname "$TARBALL")/SHA256SUMS" "$(dirname "$TARBALL")/../../SHA256SUMS"; do [ -f "$f" ] && { SUMS="$f"; break; }; done
else
  mkdir -p "$WORK/dl"; TARBALL="$WORK/dl/$TARBALL_NAME"; SUMS="$WORK/dl/SHA256SUMS"
  say "downloading $BASE_URL/server/linux/$TARBALL_NAME"
  fetch "$BASE_URL/server/linux/$TARBALL_NAME" "$TARBALL" || die "download failed"
  fetch "$BASE_URL/SHA256SUMS" "$SUMS" || die "download of SHA256SUMS failed"
fi
SHA="$(sha256sum "$TARBALL" | cut -d' ' -f1)"
if [ -n "$SUMS" ]; then
  WANT="$(awk -v n="server/linux/$(basename "$TARBALL")" -v b="$(basename "$TARBALL")" '$2==n || $2==b || $2=="*"n {print $1; exit}' "$SUMS")"
  if [ -n "$WANT" ]; then
    [ "$WANT" = "$SHA" ] || die "SHA-256 mismatch for $(basename "$TARBALL"): got $SHA, SHA256SUMS says $WANT"
    VERIFIED=1; say "SHA-256 verified against $SUMS: $SHA"
  elif [[ "$TARBALL" == "$WORK/dl/"* ]]; then die "SHA256SUMS has no entry for server/linux/$(basename "$TARBALL")"
  else warn "SHA256SUMS found but has no entry for this archive: not verified (sha256 $SHA)"; fi
else
  warn "no SHA256SUMS next to the archive: not verified (sha256 $SHA)"
fi
mkdir -p "$WORK/rel"; tar -xzf "$TARBALL" -C "$WORK/rel"
REL="$(find "$WORK/rel" -mindepth 1 -maxdepth 1 -type d | head -n1)"
for f in bin/veestadesk-hbbs bin/veestadesk-hbbr bin/veestadesk-utils deploy/install.sh deploy/update.sh deploy/configure.sh deploy/common.sh systemd/veestadesk-hbbs.service; do
  [ -e "$REL/$f" ] || die "the archive lacks $f"
done
NEW_VERSION="$(version_of "$REL/bin/veestadesk-hbbs")" || true
[ -n "$NEW_VERSION" ] || die "cannot run $REL/bin/veestadesk-hbbs on this machine ($(uname -m))"
say "release: $NEW_VERSION"

# ------------------------------------------------------ phase 1: detection
hdr "detection (read-only)"
# shellcheck source=/dev/null
OS="$( (. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-}") || true)"
say "OS: ${OS:-unknown} ($(uname -sr), $(uname -m))"
if have_systemd; then SYSTEMD=1; say "systemd: running"; else SYSTEMD=0; say "systemd: not running${ROOT:+ (test mode)}"; fi
DOCKER=0; if have_docker; then DOCKER=1; say "docker: available"; elif command -v docker >/dev/null 2>&1; then say "docker: client installed, daemon not reachable"; else say "docker: not installed"; fi

V_BIN="$(R $PREFIX)/bin/veestadesk-hbbs"
V_INSTALLED=0; V_VERSION=""
if [ -x "$V_BIN" ]; then V_INSTALLED=1; V_VERSION="$(version_of "$V_BIN")" || true; say "Veesta Desk Server installed in $PREFIX: ${V_VERSION:-version unknown}"
  if [ "$SYSTEMD" = 1 ]; then for u in "${NEW_UNITS[@]}"; do say "  $u active=$(systemctl is-active "$u" 2>/dev/null || true) enabled=$(systemctl is-enabled "$u" 2>/dev/null || true)"; done; fi
else say "Veesta Desk Server: not installed"; fi

# Related systemd units (unit files that start hbbs/hbbr or a rustdesk server container).
declare -A U_ENABLED=() U_ACTIVE=()
REL_UNITS=()
if [ "$SYSTEMD" = 1 ]; then
  while IFS= read -r f; do
    u="$(basename "$f")"
    case "$u" in veestadesk-hbbs.service|veestadesk-hbbr.service) continue ;; esac
    ex="$(systemctl show -p ExecStart --value "$u" 2>/dev/null || true)"
    if grep -Eq '(^|[/ =])(hbbs|hbbr)( |;|$)|rustdesk-server|rustdesk/rustdesk' <<<"$ex"; then
      case " ${REL_UNITS[*]} " in *" $u "*) ;; *) REL_UNITS+=("$u") ;; esac
    fi
  done < <(grep -lE '(hbbs|hbbr|rustdesk)' /etc/systemd/system/*.service /run/systemd/system/*.service /lib/systemd/system/*.service /usr/lib/systemd/system/*.service 2>/dev/null || true)
  for u in "${REL_UNITS[@]}"; do
    U_ENABLED[$u]="$(systemctl is-enabled "$u" 2>/dev/null || true)"; U_ACTIVE[$u]="$(systemctl is-active "$u" 2>/dev/null || true)"
    say "related unit $u: active=${U_ACTIVE[$u]} enabled=${U_ENABLED[$u]}"
  done
fi
is_related_unit() { case " ${REL_UNITS[*]} " in *" $1 "*) return 0 ;; esac; return 1; }

# Running server processes.
declare -A P_ROLE=() P_COMM=() P_EXE=() P_CWD=() P_UID=() P_GID=() P_MGR=() P_UNIT=() P_CID=() P_WHY=() P_OUT=() P_PM2ID=() P_PM2HOME=() P_PPID=()
PIDS=()
mkdir -p "$WORK/proc"
for d in /proc/[0-9]*; do
  pid="${d#/proc/}"; [ "$pid" = "$$" ] && continue
  comm="$(cat "$d/comm" 2>/dev/null)" || continue
  case "$comm" in hbbs|hbbr|veestadesk-hbbs|veestadesk-hbbr) ;; *) continue ;; esac
  proc_alive "$pid" || continue
  cp "$d/cmdline" "$WORK/proc/$pid.argv" 2>/dev/null || continue
  cp "$d/environ" "$WORK/proc/$pid.env" 2>/dev/null || : > "$WORK/proc/$pid.env"
  PIDS+=("$pid"); P_COMM[$pid]="$comm"
  case "$comm" in *hbbs) P_ROLE[$pid]=hbbs ;; *) P_ROLE[$pid]=hbbr ;; esac
  P_EXE[$pid]="$(readlink "$d/exe" 2>/dev/null || true)"
  P_CWD[$pid]="$(readlink "$d/cwd" 2>/dev/null || true)"
  P_UID[$pid]="$(awk '/^Uid:/{print $2}' "$d/status")"; P_GID[$pid]="$(awk '/^Gid:/{print $2}' "$d/status")"
  P_PPID[$pid]="$(awk '/^PPid:/{print $2}' "$d/status")"
  o="$(readlink "$d/fd/1" 2>/dev/null || true)"; case "$o" in /dev/*|pipe:*|socket:*|anon_inode:*|"") o="" ;; esac; P_OUT[$pid]="$o"
  cg="$(cat "$d/cgroup" 2>/dev/null || true)"
  pcomm="$(cat "/proc/${P_PPID[$pid]}/comm" 2>/dev/null || true)"
  unit="$(grep -E '^(0::|[0-9]+:name=systemd:)' <<<"$cg" | head -n1 | cut -d: -f3- | awk -F/ '{print $NF}' || true)"
  if grep -Eq 'libpod|kubepods|/lxc|machine\.slice' <<<"$cg"; then
    P_MGR[$pid]=unsupported; P_WHY[$pid]="runs in a container runtime this script does not handle (cgroup: $(grep -m1 -oE '(libpod|kubepods|lxc|machine\.slice)[^ ]*' <<<"$cg"))"
  elif grep -Eq '(docker|containerd)[/-]?[0-9a-f]{64}' <<<"$cg"; then
    P_MGR[$pid]=docker; P_CID[$pid]="$(grep -m1 -oE '[0-9a-f]{64}' <<<"$cg")"
  elif env_has "$WORK/proc/$pid.env" pm_id; then
    P_MGR[$pid]=pm2; P_PM2ID[$pid]="$(env_get "$WORK/proc/$pid.env" pm_id)"
    P_PM2HOME[$pid]="$(env_get "$WORK/proc/$pid.env" PM2_HOME)"
  elif [[ "$pcomm" =~ ^(supervisord|s6-supervise|runsv|runsvdir|monit|circusd|forever|python.*)$ ]]; then
    P_MGR[$pid]=unsupported; P_WHY[$pid]="supervised by '$pcomm', which would restart it"
  elif [ "$SYSTEMD" = 1 ] && [[ "$unit" == veestadesk-hbb[sr].service ]]; then
    P_MGR[$pid]=veesta; P_UNIT[$pid]="$unit"
  elif [ "$SYSTEMD" = 1 ] && [[ "$unit" == *.service ]] && is_related_unit "$unit"; then
    P_MGR[$pid]=systemd; P_UNIT[$pid]="$unit"
  else
    P_MGR[$pid]=bare; [[ "$unit" == *.service ]] && P_WHY[$pid]="started from $unit (not a server unit)"
  fi
done

argv_of() { mapfile -d '' -t "$2" < "$WORK/proc/$1.argv"; }
FOREIGN=(); FOREIGN_S=(); FOREIGN_R=(); UNSUPPORTED=0
for pid in "${PIDS[@]}"; do
  argv_of "$pid" A
  say "process $pid: ${P_ROLE[$pid]} exe=${P_EXE[$pid]} cwd=${P_CWD[$pid]} uid=${P_UID[$pid]} managed-by=${P_MGR[$pid]}${P_UNIT[$pid]:+ (${P_UNIT[$pid]})}${P_CID[$pid]:+ (container ${P_CID[$pid]:0:12})}${P_PM2ID[$pid]:+ (pm2 id ${P_PM2ID[$pid]})}${P_WHY[$pid]:+ - ${P_WHY[$pid]}}"
  say "    command: $(show_argv "${A[@]}")"
  for v in KEY PORT RELAY-SERVERS ALWAYS_USE_RELAY MASK DB_URL LIMIT_SPEED TOTAL_BANDWIDTH SINGLE_BANDWIDTH; do
    env_has "$WORK/proc/$pid.env" "$v" || continue
    val="$(env_get "$WORK/proc/$pid.env" "$v")"; [ "$v" = KEY ] && val="$(mask_key "$val")"
    say "    env $v=$val"
  done
  case "${P_MGR[$pid]}" in
    veesta) ;;
    unsupported) UNSUPPORTED=1; FOREIGN+=("$pid") ;;
    *) FOREIGN+=("$pid"); if [ "${P_ROLE[$pid]}" = hbbs ]; then FOREIGN_S+=("$pid"); else FOREIGN_R+=("$pid"); fi ;;
  esac
done
[ ${#PIDS[@]} -gt 0 ] || say "no hbbs/hbbr/veestadesk-hbbs/veestadesk-hbbr process is running"

# Docker containers from RustDesk server images (and those holding a server process).
declare -A C_NAME=() C_STATE=() C_RESTART=() C_NET=() C_COMPOSE=() C_MOUNTS=()
CONTAINERS=()
if [ "$DOCKER" = 1 ]; then
  while IFS=$'\t' read -r cid image; do
    [ -n "$cid" ] || continue
    keep=0; [[ "$image" =~ rustdesk|hbbs|hbbr ]] && keep=1
    for pid in "${PIDS[@]}"; do [[ "${P_CID[$pid]:-}" == "$cid"* ]] && keep=1; done
    [ "$keep" = 1 ] || continue
    full="$(docker inspect -f '{{.Id}}' "$cid")"; CONTAINERS+=("$full")
    C_NAME[$full]="$(docker inspect -f '{{.Name}}' "$full" | sed 's#^/##')"
    C_STATE[$full]="$(docker inspect -f '{{.State.Status}}' "$full")"
    C_RESTART[$full]="$(docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' "$full")"; C_RESTART[$full]="${C_RESTART[$full]:-no}"
    C_NET[$full]="$(docker inspect -f '{{.HostConfig.NetworkMode}}' "$full")"
    C_COMPOSE[$full]="$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$full" 2>/dev/null || true)"
    C_MOUNTS[$full]="$(docker inspect -f '{{range .Mounts}}{{.Source}}:{{.Destination}} {{end}}' "$full")"
    say "container ${C_NAME[$full]} (${full:0:12}) image=$image state=${C_STATE[$full]} restart=${C_RESTART[$full]} network=${C_NET[$full]} mounts=[${C_MOUNTS[$full]% }]${C_COMPOSE[$full]:+ compose-dir=${C_COMPOSE[$full]}}"
  done < <(docker ps -a --no-trunc --format '{{.ID}}\t{{.Image}}')
fi
# Active server units that own no detected process (e.g. a unit that runs `docker run`).
EXTRA_UNITS=()
for u in "${REL_UNITS[@]}"; do
  [ "${U_ACTIVE[$u]}" = active ] || continue
  owned=0; for pid in "${PIDS[@]}"; do [ "${P_UNIT[$pid]:-}" = "$u" ] && owned=1; done
  [ "$owned" = 1 ] || EXTRA_UNITS+=("$u")
done
container_of_pid() { local c; for c in "${CONTAINERS[@]}"; do [ "$c" = "${P_CID[$1]}" ] && { printf '%s' "$c"; return 0; }; done; return 1; }

# Where a running process's files can be read on the host (works for
# containers too while the process runs).
proc_dir() { printf '/proc/%s/cwd' "$1"; }

# Candidate data directories: cwd of running hbbs first, then well-known places.
CANDS=()
add_cand() { local d="$1"; [ -d "$d" ] || return 0; d="$(cd "$d" && pwd -P)"; case " ${CANDS[*]} " in *" $d "*) return 0 ;; esac; CANDS+=("$d"); }
for pid in "${FOREIGN_S[@]}"; do [ "${P_MGR[$pid]}" = docker ] || add_cand "${P_CWD[$pid]}"; done
for c in "${CONTAINERS[@]}"; do for m in ${C_MOUNTS[$c]}; do add_cand "${m%%:*}"; done; done
for u in "${REL_UNITS[@]}"; do wd="$(systemctl show -p WorkingDirectory --value "$u" 2>/dev/null || true)"; [ -n "$wd" ] && add_cand "$wd"; done
for d in /var/lib/rustdesk-server /var/lib/rustdesk /opt/rustdesk /opt/rustdesk/data /opt/rustdesk-server /opt/rustdesk-server/data \
         /root /root/rustdesk /root/rustdesk-server /srv/rustdesk /srv/rustdesk-server /data /data/rustdesk /home/*/rustdesk* "$DATA_DIR"; do
  for e in $(R "$d"); do add_cand "$e"; done
done
declare -A K_PK=() K_PUB=()
for d in "${CANDS[@]}"; do
  [ -e "$d/id_ed25519" ] || [ -e "$d/id_ed25519.pub" ] || continue
  K_PK[$d]="$(pk_of_secret_file "$d/id_ed25519" || true)"; K_PUB[$d]="$(pub_of_file "$d/id_ed25519.pub" || true)"
  db="$(find "$d" -maxdepth 1 -name 'db_v2.sqlite3*' -printf '%f (%s bytes, %TY-%Tm-%Td %TH:%TM) ' 2>/dev/null || true)"
  m="does NOT match the expected key"; [ "${K_PK[$d]}" = "$EXPECTED_KEY" ] && m="matches the expected key"
  say "key pair in $d: public key ${K_PK[$d]:-<id_ed25519 missing or malformed>} ($m)${K_PUB[$d]:+; id_ed25519.pub=${K_PUB[$d]}}; database: ${db:-none}"
done

# Listening ports.
if command -v ss >/dev/null 2>&1; then
  say "listening sockets on the default ports:"
  ss -H -ltnup 2>/dev/null | awk '{print $1, $5, $NF}' | grep -E ':(2111[5-9]) ' | sed 's/^/    /' || say "    (none)"
fi
# Things that might start an old server at boot outside systemd/docker/pm2.
BOOT_HINTS="$(grep -lE '(^|[/ ])(hbbs|hbbr)( |$)' /etc/rc.local /etc/crontab /etc/cron.d/* /var/spool/cron/crontabs/* /var/spool/cron/* 2>/dev/null | tr '\n' ' ' || true)"
[ -n "$BOOT_HINTS" ] && warn "hbbs/hbbr is mentioned in: $BOOT_HINTS(possible start at boot outside systemd)"

# -------------------------------------------- decide the mode and the source
SRC_KIND=""; SRC_DIR=""; SRC_CID=""; SRC_CPATH=""; SRC_DB=db_v2.sqlite3; SRC_PK=""; SET_FROM=""
S_PID=""; R_PID=""
[ "$UNSUPPORTED" = 0 ] || { for pid in "${FOREIGN[@]}"; do [ "${P_MGR[$pid]}" = unsupported ] && say "cannot handle process $pid: ${P_WHY[$pid]}"; done; die "stop or migrate that process by hand first; nothing was changed"; }

if [ ${#FOREIGN[@]} -gt 0 ]; then
  MODE=migrate
  [ ${#FOREIGN_S[@]} -gt 0 ] || die "an old hbbr runs but no hbbs: cannot tell where the key pair is; nothing was changed"
  declare -A seen_pk=()
  for pid in "${FOREIGN_S[@]}"; do
    k="$(pk_of_secret_file "$(proc_dir "$pid")/id_ed25519" || true)"; seen_pk["${k:-none}"]=1
  done
  [ ${#seen_pk[@]} -eq 1 ] || die "several old hbbs processes with different key pairs are running (${!seen_pk[*]}); migrate by hand"
  [ ${#FOREIGN_S[@]} -eq 1 ] || die "${#FOREIGN_S[@]} old hbbs processes are running (pids ${FOREIGN_S[*]}); this script migrates exactly one"
  S_PID="${FOREIGN_S[0]}"; [ ${#FOREIGN_R[@]} -ge 1 ] && R_PID="${FOREIGN_R[0]}"
  [ ${#FOREIGN_R[@]} -le 1 ] || warn "${#FOREIGN_R[@]} old hbbr processes run; options are taken from pid $R_PID, all are stopped"
  SRC_PK="$(pk_of_secret_file "$(proc_dir "$S_PID")/id_ed25519" || true)"
  if [ "${P_MGR[$S_PID]}" = docker ]; then
    SRC_KIND=docker; SRC_CID="$(container_of_pid "$S_PID")" || die "container ${P_CID[$S_PID]:0:12} of hbbs pid $S_PID not found with the docker CLI"
    SRC_CPATH="${P_CWD[$S_PID]}"
  else
    SRC_KIND=dir; SRC_DIR="$(cd "$(proc_dir "$S_PID")" && pwd -P)"
  fi
  SET_FROM="running processes"
elif [ "$V_INSTALLED" = 1 ]; then
  MODE=update; SRC_PK="$(pk_of_secret_file "$(R $DATA_DIR)/id_ed25519" || true)"
else
  # Nothing runs: look for a stopped installation (a key pair on disk).
  best=""; nk=0
  for d in "${!K_PK[@]}"; do [ -n "${K_PK[$d]}" ] || continue; nk=$((nk+1))
    if [ "${K_PK[$d]}" = "$EXPECTED_KEY" ]; then
      if [ -z "$best" ] || [ "$d/db_v2.sqlite3" -nt "$best/db_v2.sqlite3" ]; then best="$d"; fi
    fi
  done
  if [ -z "$best" ] && [ "$nk" = 1 ] && [ "$FORCE_KEY" = 1 ]; then for d in "${!K_PK[@]}"; do [ -n "${K_PK[$d]}" ] && best="$d"; done; fi
  if [ -n "$best" ]; then
    MODE=migrate; SRC_KIND=dir; SRC_DIR="$best"; SRC_PK="${K_PK[$best]}"; SET_FROM="stopped installation"
  elif [ "$nk" -gt 0 ]; then
    die "key pairs were found (see above) but none has the expected public key $EXPECTED_KEY; nothing was changed (use --force-key if exactly one key pair exists and you mean it)"
  else
    MODE=fresh
  fi
fi

# --------------------------------------------- options of the old server
# Effective settings follow the server's own precedence:
#   hbbs: command line > -c config file > .env in its cwd > environment > default ("-": key check on)
#   hbbr: command line > environment (.env in its cwd sets it) > default ("": no key check)
declare -A S_OPT=() R_OPT=() PASS_ENV=()
UNKNOWN_ARGS=()
parse_cli() { # role array-name -> fills OPT_CLI (canonical arg names)
  local role="$1"; local -n _a="$2"; local i=1 a n v
  declare -gA OPT_CLI=()
  while [ $i -lt ${#_a[@]} ]; do
    a="${_a[$i]}"; n=""; v=""
    case "$a" in
      --*=*) n="${a%%=*}"; v="${a#*=}" ;;
      --*) n="$a"; v="${_a[$((i+1))]:-}"; i=$((i+1)) ;;
      -?=*) n="${a:0:2}"; v="${a:3}" ;;
      -??*) n="${a:0:2}"; v="${a:2}" ;;
      -?) n="$a"; v="${_a[$((i+1))]:-}"; i=$((i+1)) ;;
      *) UNKNOWN_ARGS+=("$role: $a"); i=$((i+1)); continue ;;
    esac
    case "$role:$n" in
      *:-k|*:--key) n=KEY ;; *:-p|*:--port) n=PORT ;;
      hbbs:-c|hbbs:--config) n=CONFIG ;; hbbs:-s|hbbs:--serial) n=SERIAL ;;
      hbbs:-R|hbbs:--rendezvous-servers) n=RENDEZVOUS-SERVERS ;; hbbs:-u|hbbs:--software-url) n=SOFTWARE-URL ;;
      hbbs:-r|hbbs:--relay-servers) n=RELAY-SERVERS ;; hbbs:-M|hbbs:--rmem) n=RMEM ;; hbbs:--mask) n=MASK ;;
      *) UNKNOWN_ARGS+=("$role: $a"); i=$((i+1)); continue ;;
    esac
    OPT_CLI[$n]="$v"; i=$((i+1))
  done
}
derive_hbbs() { # argv-name envfile cwd-access-path
  local envf="$2" cwd="$3" k v
  parse_cli hbbs "$1"
  local -A m=()
  while IFS= read -r l; do k="${l%%=*}"; m[$k]="${l#*=}"; done < <(tr '\0' '\n' < "$envf" | grep -E '^[A-Z-]+=' || true)
  while IFS=$'\t' read -r k v; do [ -n "$k" ] && m[$(arg_name "$k")]="$v"; done < <(ini_entries "$cwd/.env")
  if [ -n "${OPT_CLI[CONFIG]:-}" ]; then
    local cf="${OPT_CLI[CONFIG]}"; [[ "$cf" == /* ]] || cf="$cwd/$cf"
    while IFS=$'\t' read -r k v; do [ -n "$k" ] && m[$(arg_name "$k")]="$v"; done < <(ini_entries "$cf")
  fi
  for k in "${!OPT_CLI[@]}"; do m[$k]="${OPT_CLI[$k]}"; done
  for k in "${!m[@]}"; do S_OPT[$k]="${m[$k]}"; done
  [ -n "${S_OPT[KEY]+x}" ] || S_OPT[KEY]="-"
  for k in ALWAYS_USE_RELAY MAX_DATABASE_CONNECTIONS RUST_LOG DB_URL; do env_has "$envf" "$k" && PASS_ENV[$k]="$(env_get "$envf" "$k")"; done
  return 0
}
derive_hbbr() { # argv-name envfile cwd-access-path
  local envf="$2" cwd="$3" k v
  parse_cli hbbr "$1"
  local -A e=()
  while IFS= read -r l; do k="${l%%=*}"; e[$k]="${l#*=}"; done < <(tr '\0' '\n' < "$envf" | grep -E '^[A-Za-z_]+=' || true)
  while IFS=$'\t' read -r k v; do [ -n "$k" ] && e[$k]="$v"; done < <(ini_entries "$cwd/.env")
  if [ -n "${OPT_CLI[KEY]+x}" ]; then R_OPT[KEY]="${OPT_CLI[KEY]}"; else R_OPT[KEY]="${e[KEY]:-}"; fi
  if [ -n "${OPT_CLI[PORT]:-}" ]; then R_OPT[PORT]="${OPT_CLI[PORT]}"
  elif [[ "${e[PORT]:-}" =~ ^[0-9]+$ ]] && [ "${e[PORT]}" -gt 0 ]; then R_OPT[PORT]=$(( e[PORT] + 1 )); fi
  for k in LIMIT_SPEED TOTAL_BANDWIDTH SINGLE_BANDWIDTH DOWNGRADE_THRESHOLD DOWNGRADE_START_CHECK RUST_LOG; do
    [ -n "${e[$k]+x}" ] && PASS_ENV[$k]="${e[$k]}"
  done
  return 0
}
HAVE_R_INFO=0
if [ "$MODE" = migrate ] && [ -n "$S_PID" ]; then
  argv_of "$S_PID" SA; derive_hbbs SA "$WORK/proc/$S_PID.env" "$(proc_dir "$S_PID")"
  if [ -n "$R_PID" ]; then argv_of "$R_PID" RA; derive_hbbr RA "$WORK/proc/$R_PID.env" "$(proc_dir "$R_PID")"; HAVE_R_INFO=1; fi
elif [ "$MODE" = migrate ]; then
  # Stopped installation: read the options from a related unit, if exactly one starts hbbs.
  su=""; ru=""
  for u in "${REL_UNITS[@]}"; do ex="$(systemctl show -p ExecStart --value "$u")"
    grep -Eq '(^|/)hbbs ' <<<"${ex#*argv[]=}" && su="$su $u"; grep -Eq '(^|/)hbbr ' <<<"${ex#*argv[]=}" && ru="$ru $u"; done
  unit_argv() { local ex; ex="$(systemctl show -p ExecStart --value "$1")"; ex="${ex#*argv[]=}"; ex="${ex%% ;*}"; read -r -a "$2" <<<"$ex"; }
  unit_env() { systemctl show -p Environment --value "$1" | tr ' ' '\0' > "$2"; }
  if [ "$(wc -w <<<"$su")" = 1 ]; then
    su="${su# }"; ru="${ru# }"
    unit_argv "$su" SA; unit_env "$su" "$WORK/s.env"; derive_hbbs SA "$WORK/s.env" "$SRC_DIR"; SET_FROM="unit $su"
    if [ "$(wc -w <<<"$ru")" = 1 ]; then unit_argv "$ru" RA; unit_env "$ru" "$WORK/r.env"; derive_hbbr RA "$WORK/r.env" "$SRC_DIR"; HAVE_R_INFO=1; fi
  else
    S_OPT[KEY]="-"; SET_FROM="defaults (the options of the stopped installation could not be read)"
  fi
fi

# Map to the new configuration.
N_HBBS_PORT=21116; N_HBBR_PORT=21117; N_RELAY=""; N_KEY="_"; N_HBBR_KEY=""; N_DROPIN=0; N_HBBS_ARGS=""; KEY_NOTE=""
key_class() { # value own-pk -> own|none|custom|foreign
  local v="$1" own="$2" p
  case "$v" in "") echo none; return ;; "-"|"_") echo own; return ;; esac
  [ -n "$own" ] && [ "$v" = "$own" ] && { echo own; return; }
  if p="$(pk_of_secret_string "$v")"; then if [ "$p" = "$own" ]; then echo own; else echo foreign; fi; return; fi
  echo custom
}
if [ "$MODE" = migrate ]; then
  [[ "${S_OPT[PORT]:-}" =~ ^[0-9]+$ ]] && N_HBBS_PORT="${S_OPT[PORT]}"
  [[ "${R_OPT[PORT]:-}" =~ ^[0-9]+$ ]] && N_HBBR_PORT="${R_OPT[PORT]}"
  N_RELAY="${S_OPT[RELAY-SERVERS]:-}"
  for k in RENDEZVOUS-SERVERS MASK RMEM SERIAL SOFTWARE-URL; do
    v="${S_OPT[$k]:-}"; [ -n "$v" ] || continue
    [[ "$v" =~ [[:space:]] ]] && die "old hbbs option $k contains whitespace, which the systemd unit cannot pass; migrate by hand"
    N_HBBS_ARGS+="${N_HBBS_ARGS:+ }--$(tr '[:upper:]' '[:lower:]' <<<"$k")=$v"
  done
  sk="$(key_class "${S_OPT[KEY]}" "$SRC_PK")"
  case "$sk" in
    own) N_KEY="_"; KEY_NOTE="old hbbs checked the client key against its own key pair (key setting '$(mask_key "${S_OPT[KEY]}")'; no -k means '-'); KEY=_ does the same" ;;
    none) N_KEY=""; KEY_NOTE="old hbbs ran with an EMPTY key (no key check); KEY is left empty so the new hbbs does not check either. To require the key later: $PREFIX/deploy/configure.sh --key _" ;;
    custom) N_KEY="${S_OPT[KEY]}"; KEY_NOTE="old hbbs required a custom key string; it is carried over unchanged (hidden here)" ;;
    foreign) die "old hbbs was given a private key (-k) that does not belong to the key pair in its directory; migrate by hand" ;;
  esac
  if [ "$HAVE_R_INFO" = 1 ]; then
    rk="$(key_class "${R_OPT[KEY]}" "$SRC_PK")"
    [ "$rk" = foreign ] && die "old hbbr was given a private key (-k) that does not belong to the server key pair; migrate by hand"
    case "$rk" in own) rv="_" ;; none) rv="" ;; custom) rv="${R_OPT[KEY]}" ;; esac
    if [ "$rv" != "$N_KEY" ]; then
      N_DROPIN=1; N_HBBR_KEY="$rv"
      case "$rk" in
        none) KEY_NOTE+=$'\n'"     old hbbr ran WITHOUT a key (it relays for any client); the package would pass KEY to hbbr too, so a drop-in ($DROPIN_FILE) passes HBBR_KEY= (empty) to the new relay instead: same behaviour as before. Remove the drop-in to make the relay check the key as well." ;;
        *) KEY_NOTE+=$'\n'"     old hbbr used a different key setting than hbbs; it is kept with HBBR_KEY and a drop-in ($DROPIN_FILE)." ;;
      esac
    else
      KEY_NOTE+=$'\n'"     old hbbr used the same key setting; nothing extra is needed"
    fi
  else
    KEY_NOTE+=$'\n'"     no old hbbr was found; the new relay will use the same key setting as hbbs"
  fi
fi

if [ -n "${PASS_ENV[DB_URL]:-}" ]; then
  SRC_DB="${PASS_ENV[DB_URL]#sqlite://}"; SRC_DB="${SRC_DB#./}"
  [[ "$SRC_DB" =~ [[:space:]] ]] && die "DB_URL of the old server contains whitespace; migrate by hand"
fi

# Key gate.
KEY_OK=0; [ -n "$SRC_PK" ] && [ "$SRC_PK" = "$EXPECTED_KEY" ] && KEY_OK=1
if [ "$MODE" != fresh ] && [ "$KEY_OK" = 0 ]; then
  if [ -z "$SRC_PK" ]; then
    die "no usable key pair (id_ed25519) was found for the existing installation; starting would generate a NEW key that shipped clients reject. Nothing was changed."
  elif [ "$FORCE_KEY" = 1 ]; then
    warn "--force-key: carrying over key $SRC_PK although the expected key is $EXPECTED_KEY. Shipped clients will NOT accept this server."
  else
    die "the key pair to carry over has public key $SRC_PK, but the expected key is $EXPECTED_KEY. Shipped clients would reject it. Nothing was changed (override with --force-key)."
  fi
fi

# Production needs systemd; refuse early instead of half-way.
[ "$SYSTEMD" = 1 ] || [ -n "$ROOT" ] || die "systemd is not running on this host; the package needs systemd (see SERVER_INSTALLATION.md for manual operation). Nothing was changed."
if [ "$MODE" = migrate ]; then
  for c in "${CONTAINERS[@]}"; do
    [ "${C_STATE[$c]}" = running ] || continue
    [ "${C_NET[$c]}" = host ] && continue
    while IFS= read -r l; do
      cp_="${l%%/*}"; hp="${l##*:}"
      [ "$cp_" = "$hp" ] || die "container ${C_NAME[$c]} maps container port $cp_ to host port $hp; that cannot be carried over automatically. Nothing was changed."
    done < <(docker port "$c" 2>/dev/null || true)
  done
  for pid in "${FOREIGN[@]}"; do
    if [ "${P_MGR[$pid]}" = docker ] && [ "$DOCKER" = 0 ]; then die "process $pid runs in Docker but the docker CLI/daemon is not usable"; fi
  done
fi

# pm2 helpers.
pm2_run() { # pid args...
  local pid="$1"; shift
  local uid="${P_UID[$pid]}" user home ph node="" js=""
  user="$(getent passwd "$uid" | cut -d: -f1)"; home="$(getent passwd "$uid" | cut -d: -f6)"
  ph="${P_PM2HOME[$pid]:-$home/.pm2}"
  node="$(readlink "/proc/${P_PM2DAEMON[$pid]:-0}/exe" 2>/dev/null || command -v node || true)"
  for js in "$(command -v pm2 2>/dev/null || true)" /usr/local/bin/pm2 /usr/bin/pm2 /usr/lib/node_modules/pm2/bin/pm2 /usr/local/lib/node_modules/pm2/bin/pm2 \
            "$home"/.npm-global/bin/pm2 "$home"/.nvm/versions/node/*/bin/pm2 /opt/*/bin/pm2; do
    [ -n "$js" ] && [ -e "$js" ] && break; js=""
  done
  [ -n "$js" ] && [ -n "$node" ] || { warn "pm2 command not found"; return 1; }
  js="$(readlink -f "$js")"
  say "+ pm2 $* (as $user, PM2_HOME=$ph)"
  if [ "$uid" = 0 ]; then env HOME="$home" PM2_HOME="$ph" "$node" "$js" "$@"
  else runuser -u "$user" -- env HOME="$home" PM2_HOME="$ph" "$node" "$js" "$@"; fi
}
declare -A P_PM2DAEMON=()
for pid in "${FOREIGN[@]}"; do [ "${P_MGR[$pid]}" = pm2 ] && P_PM2DAEMON[$pid]="${P_PPID[$pid]}"; done

relaunch_bare() { # pid: start the process again as it was (user, cwd, environment, arguments)
  local pid="$1" out cwd; local -a av ev
  mapfile -d '' -t av < "$BK/process-$pid.argv"; mapfile -d '' -t ev < "$BK/process-$pid.environ"
  cwd="${P_CWD[$pid]}"; out="${P_OUT[$pid]:-$BK/relaunched-$pid.log}"
  say "+ relaunch ${P_ROLE[$pid]} in $cwd as uid ${P_UID[$pid]}: $(show_argv "${av[@]}") >> $out"
  # The whole subshell is redirected so that nothing keeps this script's log pipe open.
  if [ "${P_UID[$pid]}" = 0 ]; then
    (cd "$cwd" && exec setsid env -i "${ev[@]}" "${av[@]}") < /dev/null >> "$out" 2>&1 &
  else
    (cd "$cwd" && exec setsid setpriv --reuid="${P_UID[$pid]}" --regid="${P_GID[$pid]}" --init-groups env -i "${ev[@]}" "${av[@]}") < /dev/null >> "$out" 2>&1 &
  fi
}

# ---------------------------------------------------------- phase 2: plan
hdr "plan"
PLAN=(); step() { PLAN+=("$*"); }
SAME_BINARIES=0
if [ "$MODE" = update ]; then
  SAME_BINARIES=1
  for b in veestadesk-hbbs veestadesk-hbbr veestadesk-utils; do cmp -s "$REL/bin/$b" "$(R $PREFIX)/bin/$b" || SAME_BINARIES=0; done
  say "mode: UPDATE the installed Veesta Desk Server (${V_VERSION:-?}) to $NEW_VERSION"
  say "key pair in $DATA_DIR: $SRC_PK"
  if [ "$SAME_BINARIES" = 1 ]; then
    step "nothing to update: the installed binaries are identical to the release; only verify the installation"
  else
    step "copy configuration and data to $BK (0700)"
    step "run the release's deploy/update.sh: backup to /var/backups/veestadesk-server, stop the services, replace the binaries (old ones kept as *.previous), start, roll back by itself if they do not start"
    step "refresh the management scripts in $PREFIX/deploy and the unit files if they changed (configuration and data are not touched)"
    step "verify: units active, ports listening, public key = $EXPECTED_KEY, version"
  fi
  [ ${#REL_UNITS[@]} -gt 0 ] && warn "old server units exist (${REL_UNITS[*]}); they are not running and are left as they are"
elif [ "$MODE" = migrate ]; then
  say "mode: MIGRATE from the previous server (${SET_FROM}) to Veesta Desk Server $NEW_VERSION"
  if [ "$SRC_KIND" = docker ]; then say "key pair and database: container ${C_NAME[$SRC_CID]}:$SRC_CPATH"; else say "key pair and database: $SRC_DIR"; fi
  say "public key: $SRC_PK $( [ "$KEY_OK" = 1 ] && echo '(= expected key)' || echo '(DIFFERENT from the expected key, --force-key)')"
  say "settings for $CONF_FILE:"
  say "    HBBS_PORT=$N_HBBS_PORT  HBBR_PORT=$N_HBBR_PORT  RELAY_SERVERS=${N_RELAY:-<empty>}"
  say "    KEY=$(mask_key "$N_KEY")${N_DROPIN:+$( [ "$N_DROPIN" = 1 ] && echo "  HBBR_KEY=$(mask_key "$N_HBBR_KEY") (relay only, via drop-in)")}"
  say "    HBBS_EXTRA_ARGS=${N_HBBS_ARGS:-<empty>}"
  for k in "${!PASS_ENV[@]}"; do [ "$k" = DB_URL ] || say "    $k=${PASS_ENV[$k]} (environment variable of the old server)"; done
  say "key policy: $KEY_NOTE"
  [ "$SRC_DB" = db_v2.sqlite3 ] || say "old hbbs used DB_URL=${PASS_ENV[DB_URL]}; that database ($SRC_DB) is copied as db_v2.sqlite3"
  [ ${#UNKNOWN_ARGS[@]} -eq 0 ] || warn "options of the old server that are NOT carried over: ${UNKNOWN_ARGS[*]}"
  step "create $BK (0700): key pair, database, .env, old command lines/environment, old unit files / docker inspect output, existing Veesta configuration and data"
  step "install the package with the release's deploy/install.sh --no-start (user $SVC_USER, $PREFIX, $CONF_DIR, $DATA_DIR, units); keep the new units disabled until the end"
  step "write the settings above with deploy/configure.sh --no-restart$( [ "$N_DROPIN" = 1 ] && echo "; write $DROPIN_FILE for the relay's key policy")$( [ -z "$N_KEY" ] && echo "; KEY= (empty) written directly, configure.sh refuses empty keys")"
  s="stop the old server:"
  for u in "${EXTRA_UNITS[@]}"; do s+=" systemctl stop $u (active server unit without a detected process);"; done
  for pid in "${FOREIGN[@]}"; do
    case "${P_MGR[$pid]}" in
      systemd) case "$s" in *"stop ${P_UNIT[$pid]};"*) ;; *) s+=" systemctl stop ${P_UNIT[$pid]};" ;; esac ;;
      docker) c="$(container_of_pid "$pid")"; case "$s" in *"${C_NAME[$c]};"*) ;; *) s+=" docker stop ${C_NAME[$c]};" ;; esac ;;
      pm2) s+=" pm2 stop ${P_PM2ID[$pid]} (${P_ROLE[$pid]});" ;;
      bare) s+=" SIGTERM pid $pid (${P_ROLE[$pid]});" ;;
    esac
  done
  [ ${#FOREIGN[@]} -gt 0 ] || [ ${#EXTRA_UNITS[@]} -gt 0 ] || s+=" (nothing runs)"
  step "$s"
  step "copy id_ed25519, id_ed25519.pub, db_v2.sqlite3(-wal,-shm) - consistent, after the stop - to $BK/data-after-stop and to $DATA_DIR (owner $SVC_USER, private key 0600); existing files there are moved to the backup first; check that id_ed25519 holds $SRC_PK"
  step "check that ports $((N_HBBS_PORT-1)),$N_HBBS_PORT,$((N_HBBS_PORT+2)),$N_HBBR_PORT,$((N_HBBR_PORT+2)) are free"
  step "enable and start veestadesk-hbbs and veestadesk-hbbr (deploy/start.sh); verify: units active, ports listening, key in use = $SRC_PK, version"
  if [ "$KEEP_OLD" = 1 ]; then step "--keep-old-enabled: the old server is NOT disabled at boot (it would compete for the ports after a reboot!)"
  else
    s="disable the old server at boot (nothing is removed):"
    for pid in "${FOREIGN[@]}"; do case "${P_MGR[$pid]}" in
      pm2) s+=" pm2 delete ${P_PM2ID[$pid]} + pm2 save;" ;;
      bare) s+=" (pid $pid has no boot mechanism this script knows${P_WHY[$pid]:+, ${P_WHY[$pid]}});" ;;
    esac; done
    for u in "${REL_UNITS[@]}"; do [ "${U_ENABLED[$u]}" = enabled ] && case "$s" in *" $u;"*) ;; *) s+=" systemctl disable $u;" ;; esac; done
    for c in "${CONTAINERS[@]}"; do [ "${C_RESTART[$c]}" != no ] && s+=" docker update --restart=no ${C_NAME[$c]} (was ${C_RESTART[$c]});"; done
    step "$s"
  fi
  step "on any failure after step 4: stop and disable the new services, re-enable and start exactly what was stopped"
  for c in "${CONTAINERS[@]}"; do [ -n "${C_COMPOSE[$c]}" ] && warn "${C_NAME[$c]} belongs to a docker compose project in ${C_COMPOSE[$c]}: 'docker compose up' there would start the old server again"; done
  [ -n "$BOOT_HINTS" ] && warn "check $BOOT_HINTS: whatever starts hbbs/hbbr there would compete with the new server after a reboot"
else
  say "mode: FRESH INSTALL - no previous server installation and no key pair was found."
  warn "a fresh install generates a NEW key pair. Clients with the compiled-in key $EXPECTED_KEY will NOT be able to use this server."
  step "run the release's deploy/install.sh (installs, enables and starts the services; a new key pair is generated)"
fi
i=1; for p in "${PLAN[@]}"; do printf '  %d. %s\n' "$i" "$p"; i=$((i+1)); done

if [ "$DRY" = 1 ]; then say "--dry-run: nothing was changed"; exit 0; fi
confirm() {
  local a=""
  printf '%s ' "$1"; read -r a || true; printf '\n'
  [ "$a" = "$2" ]
}
if [ "$MODE" = fresh ]; then
  if [ "$ALLOW_FRESH" != 1 ]; then
    confirm "Type FRESH to install with a new key pair (anything else aborts):" FRESH || die "aborted; nothing was changed"
  fi
elif [ "$YES" != 1 ]; then
  confirm "Proceed? Type yes:" yes || die "aborted; nothing was changed"
fi

# ----------------------------------------------------------- phase 3: act
export DESTDIR="$ROOT"
[ -n "$ROOT" ] && export BACKUP_DIR="$ROOT/var/backups/veestadesk-server"
conf_get() { sed -n "s/^$1=//p" "$(R "$CONF_FILE")" 2>/dev/null | tail -n1; }   # EnvironmentFile syntax: read, never source
verify_new() { # expected-pk
  local want="$1" ok=1 i
  if [ "$SYSTEMD" = 1 ]; then
    for i in $(seq 1 20); do systemctl is-active --quiet "${NEW_UNITS[@]}" && break; sleep 1; done
    sleep 3
    for u in "${NEW_UNITS[@]}"; do
      if systemctl is-active --quiet "$u"; then say "ok: $u active"; else say "FAILED: $u is $(systemctl is-active "$u" || true)"; ok=0; fi
    done
    local hp rp p proto port k
    hp="$(conf_get HBBS_PORT)"; hp="${hp:-21116}"; rp="$(conf_get HBBR_PORT)"; rp="${rp:-21117}"; k="$(conf_get KEY)"
    for p in "tcp $hp" "udp $hp" "tcp $((hp-1))" "tcp $rp"; do
      proto="${p% *}"; port="${p#* }"
      for i in $(seq 1 15); do port_listening "$proto" "$port" && break; sleep 1; done
      if port_listening "$proto" "$port"; then say "ok: $p listening"; else say "FAILED: $p not listening"; ok=0; fi
    done
    if [ "$k" = "_" ]; then
      if grep -q "Key: $want" < <(tail -n 200 "$LOG_DIR/hbbs.log" 2>/dev/null); then say "ok: hbbs log reports Key: $want"
      else say "FAILED: hbbs log does not report 'Key: $want'"; ok=0; fi
    fi
  fi
  local pk; pk="$(pk_of_secret_file "$(R $DATA_DIR)/id_ed25519" || true)"
  if [ "$pk" = "$want" ]; then say "ok: $DATA_DIR/id_ed25519 holds public key $pk"; else say "FAILED: key in $DATA_DIR is '${pk:-missing}', expected $want"; ok=0; fi
  [ "$(pub_of_file "$(R $DATA_DIR)/id_ed25519.pub" || true)" = "$want" ] || { say "FAILED: id_ed25519.pub differs"; ok=0; }
  say "installed: $(version_of "$(R $PREFIX)/bin/veestadesk-hbbs")"
  [ "$ok" = 1 ]
}
copy_src_file() { # name dest-dir : copy one file of the old data directory (if present)
  local dest="$2" src="$1"
  if [ "$SRC_KIND" = docker ]; then
    [[ "$src" == /* ]] || src="$SRC_CPATH/$src"
    docker cp "$SRC_CID:$src" "$dest/" >/dev/null 2>&1 || return 0
  else
    [[ "$src" == /* ]] || src="$SRC_DIR/$src"
    [ -e "$src" ] || return 0
    cp -p "$src" "$dest/"
  fi
}
copy_src_data() { # dest-dir
  local f
  for f in id_ed25519 id_ed25519.pub .env "$SRC_DB" "$SRC_DB-wal" "$SRC_DB-shm"; do copy_src_file "$f" "$1"; done
  if [ "$SRC_DB" != db_v2.sqlite3 ]; then
    local b; b="$(basename "$SRC_DB")"
    if [ "$b" != db_v2.sqlite3 ]; then
      for f in "" -wal -shm; do if [ -e "$1/$b$f" ]; then mv -f "$1/$b$f" "$1/db_v2.sqlite3$f"; fi; done
    fi
  fi
  return 0
}
set_conf() { # name value : same format as configure.sh
  local file; file="$(R "$CONF_FILE")"
  if grep -q "^$1=" "$file"; then
    awk -v n="$1" -v v="$2" 'BEGIN{FS=OFS="="} $1==n {print n "=" v; next} {print}' "$file" > "$WORK/conf.tmp"
    cat "$WORK/conf.tmp" > "$file"
  else printf '%s=%s\n' "$1" "$2" >> "$file"; fi
}
mask_conf_output() { sed -E '/(^|[[:space:]])(HBBR_)?KEY=_?$/!s/((^|[[:space:]])(HBBR_)?KEY=).*/\1<hidden>/'; }

BEFORE=""
for pid in "${FOREIGN[@]}"; do BEFORE+="    ${P_ROLE[$pid]} pid $pid (${P_MGR[$pid]}${P_UNIT[$pid]:+ ${P_UNIT[$pid]}}${P_CID[$pid]:+ container ${C_NAME[$(container_of_pid "$pid")]:-${P_CID[$pid]:0:12}}}${P_PM2ID[$pid]:+ pm2 id ${P_PM2ID[$pid]}}) $(show_argv_file "$WORK/proc/$pid.argv")"$'\n'; done
[ "$V_INSTALLED" = 1 ] && BEFORE+="    Veesta Desk Server ${V_VERSION}"$'\n'

if [ "$MODE" = fresh ]; then
  hdr "fresh install"
  run "$REL/deploy/install.sh"
  say "NEW public key: $(cat "$(R $DATA_DIR)/id_ed25519.pub" 2>/dev/null || echo '<not yet generated>')  (shipped clients expect $EXPECTED_KEY)"
  trap - ERR INT TERM; exit 0
fi

if [ "$MODE" = update ]; then
  hdr "update"
  if [ "$SAME_BINARIES" = 0 ]; then
    STAGE=prepared
    install -d -m 0700 "$BK"; mkdir -p "$BK/veestadesk-before/etc" "$BK/veestadesk-before/data"
    cp -a "$(R $CONF_DIR)/." "$BK/veestadesk-before/etc/" 2>/dev/null || true
    for f in "$(R $DATA_DIR)"/id_ed25519* "$(R $DATA_DIR)"/db_v2.sqlite3*; do [ -e "$f" ] && cp -a "$f" "$BK/veestadesk-before/data/"; done
    say "backup written to $BK"
    test_fail_point update
    if ! run "$REL/deploy/update.sh"; then die "deploy/update.sh failed (it rolls back the binaries itself when the services do not start); see the output above"; fi
    for f in "$REL"/deploy/*.sh; do install -m 0755 "$f" "$(R $PREFIX)/deploy/"; done
    install -m 0644 "$REL/deploy/veestadesk-server.conf" "$(R $PREFIX)/deploy/veestadesk-server.conf.default"
    UNITS_CHANGED=0
    for u in "${NEW_UNITS[@]}"; do cmp -s "$REL/systemd/$u" "$(R $UNIT_DIR)/$u" || { install -m 0644 "$REL/systemd/$u" "$(R $UNIT_DIR)/$u"; UNITS_CHANGED=1; say "unit $u updated"; }; done
    if [ "$UNITS_CHANGED" = 1 ] && [ "$SYSTEMD" = 1 ]; then run systemctl daemon-reload; run systemctl restart "${NEW_UNITS[@]}"; fi
  fi
  if ! verify_new "$SRC_PK"; then
    if [ "$SAME_BINARIES" = 0 ] && [ -x "$(R $PREFIX)/bin/veestadesk-hbbs.previous" ]; then
      say "verification failed: restoring the previous binaries"
      [ "$SYSTEMD" = 1 ] && systemctl stop "${NEW_UNITS[@]}" || true
      for b in veestadesk-hbbs veestadesk-hbbr veestadesk-utils; do [ -e "$(R $PREFIX)/bin/$b.previous" ] && mv -f "$(R $PREFIX)/bin/$b.previous" "$(R $PREFIX)/bin/$b"; done
      [ "$SYSTEMD" = 1 ] && systemctl start "${NEW_UNITS[@]}" || true
      say "ROLLED BACK to $(version_of "$(R $PREFIX)/bin/veestadesk-hbbs")"
    fi
    die "verification failed"
  fi
  STAGE=finished; trap - ERR INT TERM
  hdr "summary"
  say "before: Veesta Desk Server ${V_VERSION}"
  say "now:    $(version_of "$(R $PREFIX)/bin/veestadesk-hbbs"), public key $SRC_PK"
  [ "$SAME_BINARIES" = 0 ] && say "backup: $BK and /var/backups/veestadesk-server/ ; previous binaries: $PREFIX/bin/*.previous"
  [ "$SAME_BINARIES" = 0 ] && say "manual rollback: systemctl stop ${NEW_UNITS[*]}; for b in veestadesk-hbbs veestadesk-hbbr veestadesk-utils; do mv $PREFIX/bin/\$b.previous $PREFIX/bin/\$b; done; systemctl start ${NEW_UNITS[*]}"
  say "check: $PREFIX/deploy/status.sh ; $PREFIX/deploy/logs.sh -f"
  say "log: $LOGFILE"
  exit 0
fi

# ---- migration
hdr "migration"
STAGE=prepared
install -d -m 0700 "$BK"; mkdir -p "$BK/data-before-stop" "$BK/data-after-stop" "$BK/units" "$BK/docker" "$BK/veestadesk-existing"
chmod 0700 "$BK"/*
{
  echo "Backup made by server-upgrade.sh at $TS (UTC). Contains the server's PRIVATE KEY: keep it secret."
  echo "data-before-stop/  key pair, database and .env read while the old server was running"
  echo "data-after-stop/   the same, copied after the old server was stopped (consistent; this is what was installed)"
  echo "process-*.argv / process-*.environ  command line / environment (NUL separated) of the old processes"
  echo "units/ docker/     old unit definitions and docker inspect output"
  echo "veestadesk-existing/  configuration and data of a Veesta Desk Server that was already installed"
} > "$BK/README.txt"
for pid in "${FOREIGN[@]}"; do
  install -m 0600 "$WORK/proc/$pid.argv" "$BK/process-$pid.argv"; install -m 0600 "$WORK/proc/$pid.env" "$BK/process-$pid.environ"
  printf '%s pid=%s mgr=%s unit=%s container=%s pm2=%s cwd=%s exe=%s uid=%s stdout=%s\n  %s\n' "${P_ROLE[$pid]}" "$pid" "${P_MGR[$pid]}" "${P_UNIT[$pid]:-}" "${P_CID[$pid]:-}" "${P_PM2ID[$pid]:-}" \
    "${P_CWD[$pid]}" "${P_EXE[$pid]}" "${P_UID[$pid]}" "${P_OUT[$pid]:-}" "$(show_argv_file "$WORK/proc/$pid.argv")" >> "$BK/processes.txt"
done
for u in "${REL_UNITS[@]}"; do systemctl cat "$u" > "$BK/units/$u.txt" 2>/dev/null || true; done
for c in "${CONTAINERS[@]}"; do docker inspect "$c" > "$BK/docker/${C_NAME[$c]}.json" 2>/dev/null || true; done
for pid in "${FOREIGN[@]}"; do [ "${P_MGR[$pid]}" = pm2 ] && { pm2_run "$pid" describe "${P_PM2ID[$pid]}" > "$BK/pm2-${P_PM2ID[$pid]}.txt" 2>&1 || true; }; done
if [ -n "$S_PID" ]; then
  for f in id_ed25519 id_ed25519.pub .env "$SRC_DB" "$SRC_DB-wal" "$SRC_DB-shm"; do
    s="$f"; [[ "$s" == /* ]] && s="/proc/$S_PID/root$s" || s="$(proc_dir "$S_PID")/$s"
    [ -e "$s" ] && cp "$s" "$BK/data-before-stop/"
  done
else copy_src_data "$BK/data-before-stop"; fi
if [ -d "$(R $CONF_DIR)" ]; then cp -a "$(R $CONF_DIR)" "$BK/veestadesk-existing/etc"; fi
if [ -d "$(R $DATA_DIR)" ]; then cp -a "$(R $DATA_DIR)" "$BK/veestadesk-existing/data"; fi
chmod -R go-rwx "$BK"
say "backup directory $BK written"

hdr "install the package (not started)"
run "$REL/deploy/install.sh" --no-start
if [ "$SYSTEMD" = 1 ]; then run systemctl disable "${NEW_UNITS[@]}"; fi   # until the key pair is in place
test_fail_point install

hdr "carry over the settings"
CARGS=(--no-restart --hbbs-port "$N_HBBS_PORT" --hbbr-port "$N_HBBR_PORT" --relay "$N_RELAY" --hbbs-args "$N_HBBS_ARGS" --hbbr-args "")
[ -n "$N_KEY" ] && CARGS+=(--key "$N_KEY")
"$(R $PREFIX)/deploy/configure.sh" "${CARGS[@]}" 2>&1 | mask_conf_output
[ -z "$N_KEY" ] && { set_conf KEY ""; say "KEY= (empty) written: no key check, as before"; }
if [ ${#PASS_ENV[@]} -gt 0 ] || [ "$N_DROPIN" = 1 ]; then
  printf '\n# Carried over from the previous server by server-upgrade.sh (%s)\n' "$TS" >> "$(R "$CONF_FILE")"
  for k in "${!PASS_ENV[@]}"; do [ "$k" = DB_URL ] || set_conf "$k" "${PASS_ENV[$k]}"; done
fi
if [ "$N_DROPIN" = 1 ]; then
  set_conf HBBR_KEY "$N_HBBR_KEY"
  install -d -m 0755 "$(R $DROPIN_DIR)"
  cat > "$(R $DROPIN_FILE)" <<EOF
# Written by server-upgrade.sh ($TS): the relay keeps the key policy of the
# previous server, which differed from the ID server's. HBBR_KEY is set in
# $CONF_FILE (empty = the relay does not check the key).
# Delete this file (and run systemctl daemon-reload) to use KEY for the relay too.
[Service]
Environment=HBBR_KEY=
ExecStart=
ExecStart=$PREFIX/bin/veestadesk-hbbr -p \${HBBR_PORT} -k \${HBBR_KEY} \$HBBR_EXTRA_ARGS
EOF
  chmod 0644 "$(R $DROPIN_FILE)"; say "wrote $DROPIN_FILE"
  [ "$SYSTEMD" = 1 ] && run systemctl daemon-reload
fi
chmod 0640 "$(R "$CONF_FILE")"; [ -z "$ROOT" ] && chown "root:$SVC_USER" "$CONF_FILE"
say "configuration now:"; grep -E '^[A-Z_]+=' "$(R "$CONF_FILE")" | mask_conf_output | sed 's/^/    /'
test_fail_point configure

hdr "stop the old server"
STAGE=stopping
for u in "${EXTRA_UNITS[@]}"; do STOPPED+=("unit:$u"); run systemctl stop "$u"; done
for pid in "${FOREIGN[@]}"; do
  case "${P_MGR[$pid]}" in
    systemd) u="${P_UNIT[$pid]}"; case " ${STOPPED[*]} " in *" unit:$u "*) continue ;; esac
             STOPPED+=("unit:$u"); run systemctl stop "$u" ;;
    docker)  c="$(container_of_pid "$pid")"; case " ${STOPPED[*]} " in *" docker:$c "*) continue ;; esac
             STOPPED+=("docker:$c"); run docker stop -t 30 "$c" ;;
    pm2)     STOPPED+=("pm2:$pid"); pm2_run "$pid" stop "${P_PM2ID[$pid]}" ;;
    bare)    STOPPED+=("bare:$pid"); run kill -TERM "$pid" ;;
  esac
done
for pid in "${FOREIGN[@]}"; do
  for i in $(seq 1 100); do proc_alive "$pid" || break; sleep 0.2; done
  if proc_alive "$pid"; then warn "pid $pid still runs 20 s after the stop; sending SIGKILL"; kill -KILL "$pid" 2>/dev/null || true; sleep 1; fi
  ! proc_alive "$pid" || die "old process $pid does not stop"
  say "old ${P_ROLE[$pid]} pid $pid has stopped"
done
test_fail_point stop

hdr "move key pair and database"
copy_src_data "$BK/data-after-stop"
chmod -R go-rwx "$BK/data-after-stop"
[ -s "$BK/data-after-stop/id_ed25519" ] || die "id_ed25519 could not be copied from the old server"
CPK="$(pk_of_secret_file "$BK/data-after-stop/id_ed25519" || true)"
[ "$CPK" = "$SRC_PK" ] || die "the copied id_ed25519 holds '${CPK:-nothing}', not $SRC_PK"
D="$(R $DATA_DIR)"
for f in "$D"/id_ed25519 "$D"/id_ed25519.pub "$D"/db_v2.sqlite3 "$D"/db_v2.sqlite3-wal "$D"/db_v2.sqlite3-shm; do [ -e "$f" ] && rm -f "$f"; done   # copies are in $BK/veestadesk-existing
own=(); [ -z "$ROOT" ] && own=(-o "$SVC_USER" -g "$SVC_USER")
install -m 0600 "${own[@]}" "$BK/data-after-stop/id_ed25519" "$D/id_ed25519"
printf '%s' "$SRC_PK" > "$WORK/pub"; install -m 0644 "${own[@]}" "$WORK/pub" "$D/id_ed25519.pub"
[ -n "$SRC_DIR" ] && [ -n "${K_PUB[$SRC_DIR]:-}" ] && [ "${K_PUB[$SRC_DIR]}" != "$SRC_PK" ] && warn "the old id_ed25519.pub did not match id_ed25519; the new one is written from id_ed25519"
for f in db_v2.sqlite3 db_v2.sqlite3-wal db_v2.sqlite3-shm; do
  [ -e "$BK/data-after-stop/$f" ] && install -m 0600 "${own[@]}" "$BK/data-after-stop/$f" "$D/$f"
done
[ -e "$D/db_v2.sqlite3" ] || warn "the old server had no database file; a new empty one will be created (devices re-register automatically)"
[ "$(pk_of_secret_file "$D/id_ed25519")" = "$SRC_PK" ] || die "key check in $DATA_DIR failed"
say "key pair ($SRC_PK) and database are in $DATA_DIR"
test_fail_point copy

hdr "start the new server"
for p in "$((N_HBBS_PORT-1))" "$N_HBBS_PORT" "$((N_HBBS_PORT+2))" "$N_HBBR_PORT" "$((N_HBBR_PORT+2))"; do
  ! port_listening tcp "$p" || die "port $p is still in use: $(ss -H -ltnp "sport = :$p" | awk '{print $NF}')"
done
! port_listening udp "$N_HBBS_PORT" || die "UDP port $N_HBBS_PORT is still in use"
say "ports are free"
STAGE=switched
if [ "$SYSTEMD" = 1 ]; then
  run systemctl enable "${NEW_UNITS[@]}"; NEW_ENABLED=1
  run "$(R $PREFIX)/deploy/start.sh"
else
  say "TEST MODE: not starting the services"
fi
test_fail_point start
verify_new "$SRC_PK" || die "the new server did not pass verification"

if [ "$KEEP_OLD" = 0 ]; then
  hdr "disable the old server at boot"
  for e in "${STOPPED[@]}"; do
    kind="${e%%:*}"; id="${e#*:}"
    case "$kind" in
      unit) if [ "${U_ENABLED[$id]:-}" = enabled ]; then DISABLED+=("unit:$id"); run systemctl disable "$id"; fi ;;
      bare) warn "pid $id (${P_ROLE[$id]}) was a plain process: if something starts it at boot, remove that${P_WHY[$id]:+ (${P_WHY[$id]})}" ;;
    esac
  done
  for u in "${REL_UNITS[@]}"; do
    case " ${DISABLED[*]} " in *" unit:$u "*) continue ;; esac
    if [ "${U_ENABLED[$u]}" = enabled ]; then DISABLED+=("unit:$u"); run systemctl disable "$u"; fi
  done
  for c in "${CONTAINERS[@]}"; do
    if [ "${C_RESTART[$c]}" != no ]; then DISABLED+=("docker:$c:${C_RESTART[$c]}"); run docker update --restart=no "$c"; fi
  done
  test_fail_point disable
  for e in "${STOPPED[@]}"; do
    [ "${e%%:*}" = pm2 ] || continue; id="${e#*:}"
    pm2_run "$id" delete "${P_PM2ID[$id]}"
    pm2_run "$id" save || warn "pm2 save failed: run 'pm2 save' as $(getent passwd "${P_UID[$id]}" | cut -d: -f1) so pm2 does not start the old process at boot"
  done
fi
STAGE=finished; trap - ERR INT TERM

hdr "summary"
say "before:"; printf '%s' "$BEFORE"
say "release archive: $(basename "$TARBALL") sha256 $SHA ($( [ "$VERIFIED" = 1 ] && echo verified || echo 'NOT verified'))"
say "now:    $(version_of "$(R $PREFIX)/bin/veestadesk-hbbs") as veestadesk-hbbs.service + veestadesk-hbbr.service, public key $SRC_PK"
say "backup: $BK  (contains the private key; keep it secret)"
say "how to roll back by hand:"
say "    systemctl disable --now ${NEW_UNITS[*]}"
for e in "${DISABLED[@]}"; do kind="${e%%:*}"; id="${e#*:}"; case "$kind" in
  unit) say "    systemctl enable $id" ;; docker) say "    docker update --restart=${id#*:} ${C_NAME[${id%%:*}]}" ;; esac; done
for e in "${STOPPED[@]}"; do kind="${e%%:*}"; id="${e#*:}"; case "$kind" in
  unit) say "    systemctl start $id" ;;
  docker) say "    docker start ${C_NAME[$id]}" ;;
  pm2) say "    pm2 was told to forget the process: start it again with  cd ${P_CWD[$id]} && pm2 start ${P_EXE[$id]} --name <name> -- <args, see $BK/processes.txt> && pm2 save  (details: $BK/pm2-${P_PM2ID[$id]}.txt)" ;;
  bare) say "    cd ${P_CWD[$id]} && nohup $(show_argv_file "$BK/process-$id.argv") &   (environment: $BK/process-$id.environ)" ;;
esac; done
say "    (the old key pair/database were not changed; the new server's copy is in $DATA_DIR)"
say "check: $PREFIX/deploy/status.sh ; $PREFIX/deploy/logs.sh -f ; $PREFIX/deploy/configure.sh --show"
say "log: $LOGFILE"
