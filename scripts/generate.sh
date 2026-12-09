#!/usr/bin/env bash
# Generates Fazo.xcodeproj from project.yml with a pinned XcodeGen (downloaded and checksum-verified once).
#   scripts/generate.sh
# Set XCODEGEN to use an existing binary instead (e.g. one installed with Homebrew).
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.49.0
sha256=ae5598b33a19ad1e23e775d6648f97375c3529c970905f489358a21055b65e53

if [ -z "${XCODEGEN:-}" ]; then
  dir="${XCODEGEN_DIR:-${RUNNER_TEMP:-.build}/xcodegen-$version}"
  XCODEGEN="$dir/xcodegen/bin/xcodegen"
  if [ ! -x "$XCODEGEN" ]; then
    mkdir -p "$dir"
    curl -fsSL -o "$dir/xcodegen.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip"
    echo "$sha256  $dir/xcodegen.zip" | shasum -a 256 -c -
    unzip -q -o "$dir/xcodegen.zip" -d "$dir"
  fi
fi
"$XCODEGEN" --version
"$XCODEGEN" generate --spec project.yml
