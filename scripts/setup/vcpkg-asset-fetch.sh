#!/usr/bin/env bash
# vcpkg asset-source helper (used through X_VCPKG_ASSET_SOURCES=x-script,...).
#
#   vcpkg-asset-fetch.sh <url> <sha512> <dst>
#
# Some build sandboxes allow `git clone` from GitHub but refuse the
# auto-generated source tarballs (github.com/<o>/<r>/archive/<ref>.tar.gz).
# GitHub produces those tarballs with `git archive | gzip -n`, so they can be
# reproduced byte-for-byte from a shallow git fetch. vcpkg still verifies the
# SHA-512 pinned in the port, so a non-identical result is rejected, never used.
#
# Any other URL is fetched directly with curl.
set -uo pipefail
url="$1"; sha="$2"; dst="$3"

direct() { curl -fsSL --retry 3 -o "$dst" "$url"; }
ok()     { [ -s "$dst" ] && [ "$(sha512sum "$dst" | cut -d' ' -f1)" = "$sha" ]; }

if [[ "$url" =~ ^https://github\.com/([^/]+)/([^/]+)/archive/(.+)\.tar\.gz$ ]]; then
  owner="${BASH_REMATCH[1]}"; repo="${BASH_REMATCH[2]}"; ref="${BASH_REMATCH[3]}"
  if direct && ok; then exit 0; fi
  ref="${ref#refs/tags/}"; ref="${ref#refs/heads/}"
  work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
  git init -q "$work/r"
  git -C "$work/r" fetch -q --depth 1 "https://github.com/$owner/$repo.git" "$ref" \
    || git -C "$work/r" fetch -q --depth 1 "https://github.com/$owner/$repo.git" "refs/tags/$ref" \
    || exit 1
  # GitHub names the top directory <repo>-<ref>, dropping a leading "v" from
  # version tags and replacing "/" with "-". Try the candidates; the SHA-512
  # decides which one (if any) is the real archive.
  safe="${ref//\//-}"
  # The directory uses the repository's canonical spelling, which can differ in
  # case from the URL a port uses (ffmpeg/ffmpeg is really FFmpeg/FFmpeg).
  canon="$repo"
  case "$(printf '%s/%s' "$owner" "$repo" | tr '[:upper:]' '[:lower:]')" in
    ffmpeg/ffmpeg) canon="FFmpeg" ;;
  esac
  for prefix in "$canon-$safe" "$canon-${safe#v}" "$repo-$safe" "$repo-${safe#v}"; do
    git -C "$work/r" archive --format=tar --prefix="$prefix/" FETCH_HEAD | gzip -n > "$dst"
    if ok; then exit 0; fi
  done
  echo "vcpkg-asset-fetch: could not reproduce $url (sha512 mismatch)" >&2
  rm -f "$dst"; exit 1
fi
direct
