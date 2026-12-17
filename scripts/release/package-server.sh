#!/usr/bin/env bash
# Build the Veesta Desk Server release archive:
#   artifacts/server/linux/veestadesk-server-<version>-linux-x86_64.tar.gz
#     bin/       veestadesk-hbbs, veestadesk-hbbr, veestadesk-utils  (static, musl)
#     deploy/    install/configure/start/stop/restart/status/logs/backup/update/uninstall scripts
#     systemd/   veestadesk-hbbs.service, veestadesk-hbbr.service
#     LICENSE, NOTICE.md, README.md
# The loose binaries are also copied to artifacts/server/linux/bin/.
# Usage: package-server.sh [--glibc]   (--glibc packages target/release instead of the musl build)
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
TARGET_DIR="$SERVER_DIR/target/x86_64-unknown-linux-musl/release"; FLAVOR=static
if [ "${1:-}" = "--glibc" ]; then TARGET_DIR="$SERVER_DIR/target/release"; FLAVOR=glibc; fi
for b in veestadesk-hbbs veestadesk-hbbr veestadesk-utils; do
  [ -x "$TARGET_DIR/$b" ] || die "missing $TARGET_DIR/$b (build the server first; static build: see documentation/BUILD_SERVER.md)"
done
VERSION="$("$TARGET_DIR/veestadesk-hbbs" --version | awk '{print $2}')"
NAME="veestadesk-server-$VERSION-linux-x86_64"
OUT="$ARTIFACTS_DIR/server/linux"; STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/$NAME/bin" "$STAGE/$NAME/deploy" "$STAGE/$NAME/systemd" "$OUT/bin"
install -m 0755 "$TARGET_DIR"/veestadesk-hbbs "$TARGET_DIR"/veestadesk-hbbr "$TARGET_DIR"/veestadesk-utils "$STAGE/$NAME/bin/"
install -m 0755 "$SERVER_DIR"/deploy/linux/*.sh "$STAGE/$NAME/deploy/"
install -m 0644 "$SERVER_DIR"/deploy/linux/veestadesk-server.conf "$STAGE/$NAME/deploy/"
install -m 0644 "$SERVER_DIR"/systemd/veestadesk-hbbs.service "$SERVER_DIR"/systemd/veestadesk-hbbr.service "$STAGE/$NAME/systemd/"
install -m 0644 "$SERVER_DIR"/LICENSE "$SERVER_DIR"/NOTICE.md "$SERVER_DIR"/README.md "$STAGE/$NAME/"
{
  echo "Veesta Desk Server $VERSION (linux x86_64, $FLAVOR build)"
  echo "source: veestadesk-server $(git -C "$SERVER_DIR" rev-parse HEAD) (upstream rustdesk-server $UPSTREAM_SERVER_TAG $UPSTREAM_SERVER_SHA)"
  echo "hbb_common: $(git -C "$SERVER_DIR/libs/hbb_common" rev-parse HEAD)"
  echo "toolchain: $(rustc "+$SERVER_RUST_VERSION" --version)"
} > "$STAGE/$NAME/BUILD-INFO.txt"
# Reproducible archive: fixed order, owner and timestamps (commit time of the source).
STAMP="$(git -C "$SERVER_DIR" log -1 --format=%cI)"
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="$STAMP" -C "$STAGE" -czf "$OUT/$NAME.tar.gz" "$NAME"
rm -f "$OUT/bin"/veestadesk-*; cp -p "$STAGE/$NAME/bin/"* "$OUT/bin/"
log "wrote $OUT/$NAME.tar.gz ($(du -h "$OUT/$NAME.tar.gz" | cut -f1))"
file "$OUT/bin/veestadesk-hbbs" | cut -d, -f1-4
