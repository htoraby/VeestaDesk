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
  # protocol.file.allow is needed because the fork is a local sibling repository.
  git -C "$repo" -c protocol.file.allow=always submodule update --init --recursive
  git -C "$repo" submodule status --recursive
done
