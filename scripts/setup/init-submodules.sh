#!/usr/bin/env bash
# Initialise the hbb_common submodule of the client and/or server checkout.
#
# Both projects use the Veesta Desk fork of hbb_common (workspace directory
# hbb_common/, branches veestadesk-client and veestadesk-server). Their
# .gitmodules entry is the relative URL "../hbb_common", which resolves to the
# sibling repository both locally and on a Git host where the three
# repositories live next to each other.
# Usage: init-submodules.sh [REPO_DIR ...]   (default: client and server)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
repos=("$@"); [ ${#repos[@]} -gt 0 ] || repos=("$CLIENT_DIR" "$SERVER_DIR")
for repo in "${repos[@]}"; do
  [ -d "$repo/.git" ] || [ -f "$repo/.git" ] || { log "skip $repo (not a git checkout)"; continue; }
  log "initialising submodules in $repo"
  git -C "$repo" submodule init
  # Resolve ../hbb_common to the sibling fork ourselves when it exists locally:
  # git versions differ in how they resolve a relative URL without an "origin".
  fork="$(dirname "$repo")/hbb_common"
  if [ -d "$fork/.git" ]; then
    git -C "$repo" config submodule.libs/hbb_common.url "$(cd "$fork" && { pwd -W 2>/dev/null || pwd; })"
  fi
  # protocol.file.allow is needed because the fork is a local repository.
  git -C "$repo" -c protocol.file.allow=always submodule update --recursive
  git -C "$repo" submodule status --recursive
done
