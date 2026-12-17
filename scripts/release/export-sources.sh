#!/usr/bin/env bash
# Export the Veesta Desk source repositories into sources/ so that they
# survive outside this machine and can be restored by
# scripts/setup/fetch-sources.sh:
#
#   sources/veestadesk-client.bundle   commits on top of upstream tag $UPSTREAM_CLIENT_TAG
#   sources/veestadesk-server.bundle   commits on top of upstream tag $UPSTREAM_SERVER_TAG
#   sources/hbb_common.bundle          fork branches on top of the upstream submodule commits
#   sources/patches/<repo>/*.patch     the same commits as a reviewable patch series
#   sources/SOURCES.txt                branch heads and prerequisites
#
# The bundles are incremental: they contain only Veesta Desk commits and need
# the upstream repositories (public) as their base.
#
#   export-sources.sh            export committed branches
#   export-sources.sh --wip      also snapshot uncommitted work (refs/wip/snapshot)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
OUT="$VEESTA_ROOT/sources"; mkdir -p "$OUT/patches"
WIP=0; [ "${1:-}" = "--wip" ] && WIP=1

snapshot() { # repo -> prints ref to bundle (branch head, or a WIP commit when --wip and dirty)
  local repo="$1" branch="$2"
  if [ "$WIP" -eq 1 ] && [ -n "$(git -C "$repo" status --porcelain --ignore-submodules=none)" ]; then
    local idx tree commit
    idx="$(mktemp)"; cp "$(git -C "$repo" rev-parse --git-path index)" "$idx"
    GIT_INDEX_FILE="$idx" git -C "$repo" add -A
    tree="$(GIT_INDEX_FILE="$idx" git -C "$repo" write-tree)"
    commit="$(git -C "$repo" commit-tree "$tree" -p "$branch" -m "WIP snapshot (uncommitted work at export time)")"
    git -C "$repo" update-ref refs/wip/snapshot "$commit"; rm -f "$idx"
    echo refs/wip/snapshot
  else
    echo "refs/heads/$branch"
  fi
}

export_repo() { # name repo base branch...
  local name="$1" repo="$2" base="$3"; shift 3
  local refs=() b ref
  for b in "$@"; do ref="$(snapshot "$repo" "$b")"; refs+=("$ref"); done
  if [ "$name" = hbb_common ]; then
    git -C "$repo" bundle create "$OUT/$name.bundle" \
      "$UPSTREAM_HBB_COMMON_CLIENT_SHA..refs/heads/veestadesk-client" \
      "$UPSTREAM_HBB_COMMON_SERVER_SHA..refs/heads/veestadesk-server" >/dev/null 2>&1
  else
    local spec=("$base..refs/heads/$1"); [ "${refs[0]}" = refs/wip/snapshot ] && spec+=("$base..refs/wip/snapshot")
    git -C "$repo" bundle create "$OUT/$name.bundle" "${spec[@]}" >/dev/null 2>&1 || \
      git -C "$repo" bundle create "$OUT/$name.bundle" "$base..${refs[0]}" >/dev/null 2>&1
  fi
  log "$name: $(du -h "$OUT/$name.bundle" | cut -f1) bundle"
}

patches() { # name repo base branch
  local name="$1" repo="$2" base="$3" branch="$4" dir="$OUT/patches/$1"
  rm -rf "$dir"; mkdir -p "$dir"
  if [ "$(git -C "$repo" rev-list --count "$base..$branch")" -gt 0 ]; then
    git -C "$repo" format-patch --quiet --binary -M -o "$dir" "$base..$branch"
  fi
}

export_repo veestadesk-client "$CLIENT_DIR" "$UPSTREAM_CLIENT_SHA" veestadesk
export_repo veestadesk-server "$SERVER_DIR" "$UPSTREAM_SERVER_SHA" veestadesk
export_repo hbb_common "$VEESTA_ROOT/hbb_common" "" veestadesk-client veestadesk-server
patches veestadesk-client "$CLIENT_DIR" "$UPSTREAM_CLIENT_SHA" veestadesk
patches veestadesk-server "$SERVER_DIR" "$UPSTREAM_SERVER_SHA" veestadesk
patches hbb_common-client "$VEESTA_ROOT/hbb_common" "$UPSTREAM_HBB_COMMON_CLIENT_SHA" veestadesk-client
patches hbb_common-server "$VEESTA_ROOT/hbb_common" "$UPSTREAM_HBB_COMMON_SERVER_SHA" veestadesk-server

{
  echo "# Veesta Desk source export — $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "client  upstream $UPSTREAM_CLIENT_URL tag $UPSTREAM_CLIENT_TAG ($UPSTREAM_CLIENT_SHA)"
  echo "client  branch veestadesk $(git -C "$CLIENT_DIR" rev-parse refs/heads/veestadesk) ($(git -C "$CLIENT_DIR" rev-list --count "$UPSTREAM_CLIENT_SHA..veestadesk") commits)"
  git -C "$CLIENT_DIR" rev-parse -q --verify refs/wip/snapshot >/dev/null && [ "$WIP" -eq 1 ] && echo "client  wip refs/wip/snapshot $(git -C "$CLIENT_DIR" rev-parse refs/wip/snapshot)"
  echo "server  upstream $UPSTREAM_SERVER_URL tag $UPSTREAM_SERVER_TAG ($UPSTREAM_SERVER_SHA)"
  echo "server  branch veestadesk $(git -C "$SERVER_DIR" rev-parse refs/heads/veestadesk) ($(git -C "$SERVER_DIR" rev-list --count "$UPSTREAM_SERVER_SHA..veestadesk") commits)"
  git -C "$SERVER_DIR" rev-parse -q --verify refs/wip/snapshot >/dev/null && [ "$WIP" -eq 1 ] && echo "server  wip refs/wip/snapshot $(git -C "$SERVER_DIR" rev-parse refs/wip/snapshot)"
  echo "hbb_common upstream $UPSTREAM_HBB_COMMON_URL"
  echo "hbb_common branch veestadesk-client $(git -C "$VEESTA_ROOT/hbb_common" rev-parse veestadesk-client) on $UPSTREAM_HBB_COMMON_CLIENT_SHA"
  echo "hbb_common branch veestadesk-server $(git -C "$VEESTA_ROOT/hbb_common" rev-parse veestadesk-server) on $UPSTREAM_HBB_COMMON_SERVER_SHA"
} > "$OUT/SOURCES.txt"
cat "$OUT/SOURCES.txt"
