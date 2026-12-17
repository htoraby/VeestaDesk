#!/usr/bin/env bash
# Restore the three Veesta Desk source repositories next to this workspace:
#
#   hbb_common/          fork of rustdesk/hbb_common (branches veestadesk-client, veestadesk-server)
#   veestadesk/          client  = upstream rustdesk        tag 1.5.5  + Veesta Desk commits
#   veestadesk-server/   server  = upstream rustdesk-server tag 1.1.16 + Veesta Desk commits
#
# Each repository is cloned from its public upstream (full history, remote
# name "upstream") and the Veesta Desk commits are fetched from the
# incremental bundles in sources/. Existing checkouts are left alone unless
# they are missing the Veesta Desk branch.
#
#   fetch-sources.sh [--dest DIR]     (default: the workspace root)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
DEST="$VEESTA_ROOT"
[ "${1:-}" = "--dest" ] && { DEST="$(mkdir -p "$2" && cd "$2" && pwd)"; }
SRC="$VEESTA_ROOT/sources"
for b in veestadesk-client veestadesk-server hbb_common; do [ -f "$SRC/$b.bundle" ] || die "missing $SRC/$b.bundle"; done

clone() { # dir url
  if [ ! -d "$1/.git" ]; then
    log "cloning $2"
    git clone --quiet --origin upstream "$2" "$1"
  fi
}

# --- hbb_common fork ---------------------------------------------------------
clone "$DEST/hbb_common" "$UPSTREAM_HBB_COMMON_URL"
git -C "$DEST/hbb_common" fetch --quiet upstream "$UPSTREAM_HBB_COMMON_CLIENT_SHA" "$UPSTREAM_HBB_COMMON_SERVER_SHA" 2>/dev/null || true
git -C "$DEST/hbb_common" bundle verify "$SRC/hbb_common.bundle" >/dev/null
cur="$(git -C "$DEST/hbb_common" symbolic-ref --short -q HEAD || true)"
case "$cur" in veestadesk-client|veestadesk-server) git -C "$DEST/hbb_common" checkout --quiet --detach ;; esac
git -C "$DEST/hbb_common" fetch --quiet "$SRC/hbb_common.bundle" \
    '+refs/heads/veestadesk-client:refs/heads/veestadesk-client' '+refs/heads/veestadesk-server:refs/heads/veestadesk-server'
git -C "$DEST/hbb_common" checkout --quiet veestadesk-client
log "hbb_common: $(git -C "$DEST/hbb_common" log --oneline -1 veestadesk-client) / $(git -C "$DEST/hbb_common" log --oneline -1 veestadesk-server)"

# Path of the local fork in the form native git understands (pwd -W on Git for Windows).
FORK_URL="$(cd "$DEST/hbb_common" && { pwd -W 2>/dev/null || pwd; })"

restore() { # dir url tag bundle
  local dir="$1" url="$2" tag="$3" bundle="$4"
  clone "$dir" "$url"
  git -C "$dir" rev-parse -q --verify "refs/tags/$tag" >/dev/null || git -C "$dir" fetch --quiet --tags upstream
  git -C "$dir" bundle verify "$bundle" >/dev/null
  if [ "$(git -C "$dir" symbolic-ref --short -q HEAD || true)" = veestadesk ]; then
    if [ -n "$(git -C "$dir" status --porcelain --ignore-submodules)" ]; then
      die "$dir has uncommitted changes on branch veestadesk; not touching it"
    fi
    git -C "$dir" checkout --quiet --detach
  fi
  git -C "$dir" fetch --quiet "$bundle" '+refs/heads/veestadesk:refs/heads/veestadesk'
  git -C "$dir" checkout --quiet veestadesk
  # The submodule URL is the relative ../hbb_common. How git resolves it without
  # an "origin" remote depends on the git version (older: the sibling directory;
  # newer: relative to the only remote, i.e. the upstream project, which does not
  # have the fork's commits). Point it at the local fork explicitly.
  git -C "$dir" submodule init --quiet
  git -C "$dir" config submodule.libs/hbb_common.url "$FORK_URL"
  git -C "$dir" -c protocol.file.allow=always submodule update --quiet --recursive
  log "$(basename "$dir"): $(git -C "$dir" log --oneline -1) ($(git -C "$dir" rev-list --count "$tag..veestadesk") commits on $tag); hbb_common $(git -C "$dir/libs/hbb_common" rev-parse --short HEAD)"
}
restore "$DEST/veestadesk"        "$UPSTREAM_CLIENT_URL" "$UPSTREAM_CLIENT_TAG" "$SRC/veestadesk-client.bundle"
restore "$DEST/veestadesk-server" "$UPSTREAM_SERVER_URL" "$UPSTREAM_SERVER_TAG" "$SRC/veestadesk-server.bundle"
log "sources restored under $DEST"
