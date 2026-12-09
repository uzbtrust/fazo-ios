#!/usr/bin/env bash
# Last step of .github/workflows/release.yml: publishes dist/Fazo.ipa (stable name), dist/Fazo-<version>.ipa and
# SHA256SUMS.txt as the latest GitHub Release, then checks that
# https://github.com/<repo>/releases/latest/download/Fazo.ipa serves exactly this file. Re-runnable.
# Needs: GH_TOKEN, GITHUB_REPOSITORY, VERSION.
set -euo pipefail
repo="$GITHUB_REPOSITORY"
tag="v$VERSION"
files=(dist/Fazo.ipa "dist/Fazo-$VERSION.ipa" dist/SHA256SUMS.txt)

if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
  gh release upload "$tag" "${files[@]}" --repo "$repo" --clobber
  gh release edit "$tag" --repo "$repo" --draft=false --prerelease=false --latest
else
  gh release create "$tag" "${files[@]}" --repo "$repo" --title "Fazo $VERSION (iOS)" \
    --notes-file .github/release-notes.md --latest
fi
gh release view "$tag" --repo "$repo" --json url,assets --jq '.url, (.assets[] | "  \(.name) \(.size)")'

# The permanent link must now lead to this tag's file, byte for byte.
url="https://github.com/$repo/releases/latest/download/Fazo.ipa"
for _ in $(seq 1 24); do
  location=$(curl -sI "$url" | tr -d '\r' | awk 'tolower($1) == "location:" {print $2; exit}')
  case "$location" in */download/$tag/Fazo.ipa) break ;; esac
  sleep 5
done
echo "$url -> $location"
case "$location" in */download/$tag/Fazo.ipa) ;; *) echo "latest link does not point at $tag" >&2; exit 1 ;; esac
work="$(mktemp -d)"
curl -fsSL -o "$work/Fazo.ipa" "$url"
cmp "$work/Fazo.ipa" dist/Fazo.ipa
echo "latest/download/Fazo.ipa serves $tag ($(shasum -a 256 "$work/Fazo.ipa" | cut -d' ' -f1))"
