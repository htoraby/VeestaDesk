#!/usr/bin/env bash
# Build Veesta Desk Server (release) with the pinned Rust toolchain.
# Usage: build-server.sh [--baseline]   (--baseline only changes the log label)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
cd "$SERVER_DIR"
# Only populate the submodule when it is missing; never move an existing checkout.
[ -f libs/hbb_common/Cargo.toml ] || "$VEESTA_ROOT/scripts/setup/init-submodules.sh" "$SERVER_DIR"
log "building server with Rust $SERVER_RUST_VERSION in $SERVER_DIR"
cargo "+$SERVER_RUST_VERSION" build --release --locked "$@"
# sqlx touches the tracked sample database while compiling; put it back.
git checkout -- db_v2.sqlite3 2>/dev/null || true
ls -la target/release | grep -E '^-rwx' || true
