#!/usr/bin/env bash
# Set the Veesta Desk client version everywhere it is written down.
#
#   scripts/release/set-version.sh X.Y.Z
#
# A release that clients should update to must have a higher X.Y.Z than the
# one they run (three plain numbers; the updater compares them numerically).
# The upstream base the code was forked from stays recorded in scripts/env.sh
# (UPSTREAM_CLIENT_TAG) and is not touched.
#
# Files changed (client repository unless noted):
#   Cargo.toml, libs/portable/Cargo.toml, Cargo.lock   crate versions
#   flutter/pubspec.yaml                               version and build number (+1)
#   res/*.spec, res/PKGBUILD, appimage/*.yml           Linux packaging
#   .github/workflows/*.yml                            VERSION variables
#   (workspace) .github/workflows/build-windows.yml    VERSION variable
# Commit the result in the client repository and export the sources
# (scripts/release/export-sources.sh) before building.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
NEW="${1:-}"
[[ "$NEW" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: set-version.sh X.Y.Z"
cd "$CLIENT_DIR"
OLD="$(sed -n '1,10s/^version = "\(.*\)"$/\1/p' Cargo.toml | head -1)"
[ -n "$OLD" ] || die "could not read the current version from Cargo.toml"
[ "$OLD" != "$NEW" ] || { log "version is already $NEW"; exit 0; }
OLD_RE="${OLD//./\\.}"
log "client version $OLD -> $NEW"

# crate versions: only the [package] version line near the top of each manifest
sed -i "1,10s/^version = \"$OLD_RE\"$/version = \"$NEW\"/" Cargo.toml libs/portable/Cargo.toml
# Cargo.lock: the entries of the two crates themselves
for crate in veestadesk veestadesk-portable-packer; do
  if grep -q "^name = \"$crate\"$" Cargo.lock; then
    sed -i "/^name = \"$crate\"$/{n;s/^version = \"$OLD_RE\"$/version = \"$NEW\"/}" Cargo.lock
  fi
done
# Flutter: "version: X.Y.Z+BUILD", build number goes up by one
BUILD="$(sed -n 's/^version: [0-9.]*+\([0-9]*\)$/\1/p' flutter/pubspec.yaml)"
[ -n "$BUILD" ] || die "could not read the build number from flutter/pubspec.yaml"
sed -i "s/^version: $OLD_RE+$BUILD$/version: $NEW+$((BUILD + 1))/" flutter/pubspec.yaml
# Linux packaging
sed -i "s/^Version:\(\s*\)$OLD_RE$/Version:\1$NEW/" res/rpm.spec res/rpm-flutter.spec res/rpm-flutter-suse.spec
sed -i "s/^pkgver=$OLD_RE$/pkgver=$NEW/" res/PKGBUILD
sed -i "s/^\(\s*version: \)$OLD_RE$/\1$NEW/" appimage/AppImageBuilder-x86_64.yml appimage/AppImageBuilder-aarch64.yml
# CI
sed -i "s/^\(\s*VERSION: \)\"$OLD_RE\"/\1\"$NEW\"/" .github/workflows/*.yml "$VEESTA_ROOT/.github/workflows/build-windows.yml"

echo "remaining mentions of $OLD (expected: comments about the upstream base only):"
grep -rn "$OLD_RE" Cargo.toml libs/portable/Cargo.toml flutter/pubspec.yaml res/*.spec res/PKGBUILD appimage/*.yml \
  .github/workflows/*.yml "$VEESTA_ROOT/.github/workflows/build-windows.yml" 2>/dev/null | grep -v '^\S*:[0-9]*:\s*#' || echo "  none"
log "done. Check 'git -C $CLIENT_DIR diff --stat', commit, then scripts/release/export-sources.sh"
