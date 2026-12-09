#!/usr/bin/env bash
# Packs an unsigned device build into an .ipa: Payload/Fazo.app, nothing else.
#   scripts/package-ipa.sh build/Fazo.xcarchive/Products/Applications/Fazo.app dist/Fazo.ipa
# Removes anything that would get in the way of re-signing by a sideloading tool: a leftover signature,
# a provisioning profile, entitlement stubs, extended attributes, .DS_Store.
set -euo pipefail
app="${1:?usage: package-ipa.sh <Fazo.app> <out.ipa>}"
out="${2:?usage: package-ipa.sh <Fazo.app> <out.ipa>}"
test -d "$app"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/Payload"
ditto "$app" "$stage/Payload/Fazo.app"
bundle="$stage/Payload/Fazo.app"

rm -rf "$bundle/_CodeSignature" "$bundle/embedded.mobileprovision" "$bundle/archived-expanded-entitlements.xcent"
find "$bundle" -name '.DS_Store' -delete
# A bare Mach-O signature from the linker (ad-hoc, "linker-signed") is harmless, but strip it so the IPA is
# plainly unsigned: every tool signs it from scratch.
codesign --remove-signature "$bundle/Fazo" 2>/dev/null || true
xattr -cr "$bundle"

mkdir -p "$(dirname "$out")"
out_abs="$(cd "$(dirname "$out")" && pwd)/$(basename "$out")"
rm -f "$out_abs"
(cd "$stage" && zip -qry -X "$out_abs" Payload)
echo "packed $out_abs ($(du -h "$out_abs" | cut -f1))"
