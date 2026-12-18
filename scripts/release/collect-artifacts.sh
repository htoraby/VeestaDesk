#!/usr/bin/env bash
# Collect the built release artifacts into artifacts/ and write SHA-256
# checksums. Only files that actually exist are collected; nothing is built.
#   artifacts/client/linux/veestadesk-<ver>-linux-x86_64.deb (+ .rpm, -suse.rpm)
#   artifacts/server/linux/veestadesk-server-<ver>-linux-x86_64.tar.gz, bin/
#   artifacts/SHA256SUMS, artifacts/MANIFEST.md
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
A="$ARTIFACTS_DIR"; mkdir -p "$A/client/linux" "$A/server/linux" "$A/updates"
shopt -s nullglob
for f in "$CLIENT_DIR"/veestadesk-*.deb; do
  v="$(dpkg-deb -f "$f" Version)"; cp -p "$f" "$A/client/linux/veestadesk-$v-linux-x86_64.deb"
done
for f in "$CLIENT_DIR"/veestadesk-*.x86_64.rpm; do
  v="$(rpm -qp --queryformat '%{VERSION}' "$f" 2>/dev/null)"; cp -p "$f" "$A/client/linux/veestadesk-$v-linux-x86_64.rpm"
done
for f in "$CLIENT_DIR"/veestadesk-*.x86_64-suse.rpm; do
  v="$(rpm -qp --queryformat '%{VERSION}' "$f" 2>/dev/null)"; cp -p "$f" "$A/client/linux/veestadesk-$v-linux-x86_64-suse.rpm"
done
[ -n "$(ls "$A"/server/linux/veestadesk-server-*.tar.gz 2>/dev/null)" ] || log "note: no server archive yet (scripts/release/package-server.sh)"
cd "$A"
find client server updates -type f ! -name '.gitkeep' | LC_ALL=C sort | xargs -r sha256sum > SHA256SUMS
{
  echo "# Veesta Desk release artifacts"
  echo
  echo "Generated $(date -u +%Y-%m-%dT%H:%M:%SZ) by \`scripts/release/collect-artifacts.sh\`."
  echo "Client source: \`$(git -C "$CLIENT_DIR" rev-parse HEAD)\` (upstream $UPSTREAM_CLIENT_TAG). Server source: \`$(git -C "$SERVER_DIR" rev-parse HEAD)\` (upstream $UPSTREAM_SERVER_TAG)."
  echo
  echo "| File | Size | SHA-256 |"
  echo "| --- | ---: | --- |"
  while read -r sum file; do
    printf '| `%s` | %s | `%s` |\n' "$file" "$(du -h "$file" | cut -f1)" "$sum"
  done < SHA256SUMS
  echo
  echo "Verify with \`sha256sum -c SHA256SUMS\` in this directory."
  echo
  echo "The Windows files come from the GitHub Actions workflow .github/workflows/build-windows.yml (unsigned). No macOS, Android or iOS artifact has been built; those directories are intentionally empty."
} > MANIFEST.md
for d in client/windows client/macos client/android client/ios server/windows server/docker; do mkdir -p "$d"; [ -n "$(ls -A "$d")" ] || echo "No artifact has been built for this platform yet. See documentation/." > "$d/README.md"; done
cat SHA256SUMS
