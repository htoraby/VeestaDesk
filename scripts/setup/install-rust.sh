#!/usr/bin/env bash
# Install the pinned Rust toolchains and the flutter_rust_bridge code generator.
#   client: Rust 1.75.0 (upstream flutter-build.yml RUST_VERSION)
#   server: Rust 1.90.0 (upstream rustdesk-server build.yaml)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"

if ! command -v rustup >/dev/null 2>&1; then
  log "installing rustup"
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none
  source "$HOME/.cargo/env"
fi
for v in "$CLIENT_RUST_VERSION" "$SERVER_RUST_VERSION"; do
  log "installing Rust $v"
  rustup toolchain install "$v" --profile minimal --component rustfmt
done

# Bridge generator tools are built with the client toolchain, exactly as in
# upstream bridge.yml. They are only needed when src/flutter_ffi.rs changes.
if [ "${SKIP_BRIDGE_TOOLS:-0}" != "1" ]; then
  if ! cargo expand --version 2>/dev/null | grep -q "$CARGO_EXPAND_VERSION"; then
    log "installing cargo-expand $CARGO_EXPAND_VERSION"
    cargo "+$CLIENT_RUST_VERSION" install cargo-expand --version "$CARGO_EXPAND_VERSION" --locked
  fi
  if ! flutter_rust_bridge_codegen --version 2>/dev/null | grep -q "$FLUTTER_RUST_BRIDGE_VERSION"; then
    log "installing flutter_rust_bridge_codegen $FLUTTER_RUST_BRIDGE_VERSION"
    cargo "+$CLIENT_RUST_VERSION" install flutter_rust_bridge_codegen \
      --version "$FLUTTER_RUST_BRIDGE_VERSION" --features "uuid" --locked
  fi
fi
rustup toolchain list
