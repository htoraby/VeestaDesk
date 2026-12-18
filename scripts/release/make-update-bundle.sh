#!/usr/bin/env bash
# Build the signed self-update bundle for one Veesta Desk client release.
#
#   VEESTADESK_UPDATE_ED25519_SEED=<base64 secret> \
#     scripts/release/make-update-bundle.sh --version X.Y.Z [options]
#
#   --version X.Y.Z   version of the installers (must be what they were built as)
#   --win-dir DIR     where the Windows installers are
#                     (default: artifacts/client/windows)
#   --out DIR         output directory (default: artifacts/updates)
#   --base-url URL    release base the clients were built with
#                     (default: the value compiled into hbb_common/src/branding.rs)
#   --no-latest       do not put latest.json into the bundle (publish the files
#                     without offering the release to clients yet)
#
# The bundle is a tar.gz with this tree, exactly what the client asks for:
#   updates/latest.json                                {"url": "<base>/releases/tag/X.Y.Z"}
#   updates/releases/tag/X.Y.Z/index.html              download page for people
#   updates/releases/download/X.Y.Z/veestadesk-update.json      signed metadata
#   updates/releases/download/X.Y.Z/veestadesk-update.json.sig  Ed25519 signature
#   updates/releases/download/X.Y.Z/veestadesk-X.Y.Z-*.exe|msi  installers
# Install it on the server with:
#   sudo /opt/veestadesk-server/deploy/publish-update.sh <bundle.tar.gz or URL>
#
# The secret key is read from the environment only and is never written to
# disk. Clients trust nothing in the bundle except what the signature covers:
# the metadata, and through it the size and SHA-256 of every installer.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
VERSION=""; WIN_DIR="$ARTIFACTS_DIR/client/windows"; OUT="$ARTIFACTS_DIR/updates"; BASE=""; LATEST=1
while [ $# -gt 0 ]; do
  case "$1" in
    --version) VERSION="$2"; shift ;;
    --win-dir) WIN_DIR="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    --base-url) BASE="$2"; shift ;;
    --no-latest) LATEST=0 ;;
    -h|--help) sed -n '2,27p' "$0"; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac; shift
done
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "--version X.Y.Z is required"
[ -n "${VEESTADESK_UPDATE_ED25519_SEED:-}" ] || die "VEESTADESK_UPDATE_ED25519_SEED is not set (base64 of the 32-byte release key seed)"
BRANDING="$VEESTA_ROOT/hbb_common/src/branding.rs"
const() { sed -n "s/^pub const $1: &str = \"\(.*\)\";$/\1/p" "$BRANDING" | head -1; }
[ -n "$BASE" ] || BASE="$(const DEFAULT_UPDATE_BASE_URL)"
BASE="${BASE%/}"
PUBLIC_KEY="$(const DEFAULT_UPDATE_PUBLIC_KEY)"
[ -n "$BASE" ] && [ -n "$PUBLIC_KEY" ] || die "could not read the update base URL / public key from $BRANDING"
TOOL="$CLIENT_DIR/res/update/generate_update_metadata.py"
[ -f "$TOOL" ] || die "missing $TOOL"

# installer -> (platform, arch, format, published file name); these triples are
# what the clients ask for (src/updater/artifact.rs: current_update_*).
declare -a SPECS=(
  "veestadesk-windows-x64.exe|windows|x86_64|exe|veestadesk-$VERSION-x86_64.exe"
  "veestadesk-windows-x64.msi|windows|x86_64|msi|veestadesk-$VERSION-x86_64.msi"
  "veestadesk-windows-x86.exe|windows|x86|exe|veestadesk-$VERSION-x86-sciter.exe"
)
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
REL="$WORK/updates/releases/download/$VERSION"; TAG="$WORK/updates/releases/tag/$VERSION"
mkdir -p "$REL" "$TAG"
ARGS=(); FILES=()
for spec in "${SPECS[@]}"; do
  IFS='|' read -r src platform arch format name <<<"$spec"
  if [ ! -f "$WIN_DIR/$src" ]; then log "note: $WIN_DIR/$src not found, left out of this release"; continue; fi
  cp -p "$WIN_DIR/$src" "$REL/$name"
  ARGS+=(--artifact "$platform" "$arch" "$format" "$REL/$name"); FILES+=("$REL/$name")
done
[ "${#FILES[@]}" -gt 0 ] || die "no installers found in $WIN_DIR"

NOW="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
COMMON=(--version "$VERSION" --release-id "$VERSION" --package-id veestadesk --release-base-url "$BASE/releases/download")
( cd "$(dirname "$TOOL")" && python3 "$TOOL" sign "${ARGS[@]}" "${COMMON[@]}" --published-at "$NOW" \
    --metadata-out "$REL/veestadesk-update.json" --signature-out "$REL/veestadesk-update.json.sig" )
# Check the result with the PUBLIC key the clients have compiled in: a bundle
# signed with any other secret would be rejected by every client.
VARGS=(); for f in "${FILES[@]}"; do VARGS+=(--artifact "$f"); done
( cd "$(dirname "$TOOL")" && VEESTADESK_UPDATE_ED25519_PUBLIC_KEY="$PUBLIC_KEY" python3 "$TOOL" verify \
    --metadata "$REL/veestadesk-update.json" --signature "$REL/veestadesk-update.json.sig" "${VARGS[@]}" "${COMMON[@]}" ) \
  || die "the signature does not verify with the public key compiled into the clients ($PUBLIC_KEY): wrong secret key?"
log "metadata signed and verified against the compiled-in public key"

[ "$LATEST" -eq 1 ] && printf '{"url":"%s/releases/tag/%s"}\n' "$BASE" "$VERSION" > "$WORK/updates/latest.json"
{
  echo '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
  echo "<title>Veesta Desk $VERSION</title>"
  echo '<style>body{font:16px/1.5 system-ui,sans-serif;max-width:46rem;margin:3rem auto;padding:0 1rem;color:#111827}code{font-size:.8em;word-break:break-all;color:#4b5563}li{margin:.8rem 0}a{color:#2563eb}</style></head><body>'
  echo "<h1>Veesta Desk $VERSION</h1><p>Published $NOW. Installed clients update themselves; the files are here for manual installation.</p><ul>"
  for f in "${FILES[@]}"; do
    n="$(basename "$f")"; echo "<li><a href=\"../../download/$VERSION/$n\">$n</a> ($(( $(stat -c %s "$f") / 1048576 )) MB)<br><code>SHA-256 $(sha256sum "$f" | cut -d' ' -f1)</code></li>"
  done
  echo '</ul></body></html>'
} > "$TAG/index.html"

mkdir -p "$OUT"
BUNDLE="$OUT/veestadesk-update-bundle-$VERSION.tar.gz"
tar -C "$WORK" --owner=0 --group=0 --numeric-owner --sort=name -czf "$BUNDLE" updates
( cd "$OUT" && sha256sum "$(basename "$BUNDLE")" > "$(basename "$BUNDLE").sha256" )
log "wrote $BUNDLE ($(du -h "$BUNDLE" | cut -f1))"
tar -tzf "$BUNDLE" | sed 's/^/    /'
echo "sha256: $(cut -d' ' -f1 "$BUNDLE.sha256")"
echo "publish on the server:  sudo /opt/veestadesk-server/deploy/publish-update.sh $(basename "$BUNDLE")"
