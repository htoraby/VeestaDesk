#!/usr/bin/env bash
# Build the RPM packages of the Linux client from an existing Flutter build
# (run scripts/build/build-client-linux.sh first; it also produces the .deb).
# Follows the upstream CI steps:  HBB=<repo> rpmbuild res/rpm-flutter.spec -bb
#   package-client-linux.sh [SOURCE_DIR]
# Output: <SOURCE_DIR>/veestadesk-<version>-0.x86_64.rpm  and  ...-suse.rpm
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
SRC="$(cd "${1:-$CLIENT_DIR}" && pwd)"
command -v rpmbuild >/dev/null || die "rpmbuild not installed (scripts/setup/install-system-deps.sh)"
[ -x "$SRC/flutter/build/linux/x64/release/bundle/veestadesk" ] || die "no Flutter build in $SRC"
TOP="$(mktemp -d)"; trap 'rm -rf "$TOP"' EXIT
cd "$SRC"
for spec in rpm-flutter.spec rpm-flutter-suse.spec; do
  suffix=""; [ "$spec" = rpm-flutter-suse.spec ] && suffix="-suse"
  rm -rf "$TOP/RPMS"
  HBB="$SRC" rpmbuild --define "_topdir $TOP" "./res/$spec" -bb > "$TOP/$spec.log" 2>&1 || { tail -20 "$TOP/$spec.log"; die "rpmbuild $spec failed"; }
  for rpm in "$TOP"/RPMS/x86_64/veestadesk-*.rpm; do
    out="$SRC/$(basename "${rpm%.rpm}")$suffix.rpm"; mv "$rpm" "$out"; log "built $(basename "$out") ($(du -h "$out" | cut -f1))"
  done
done
