#!/usr/bin/env bash
# Checks an IPA before it is published:
#   scripts/check-ipa.sh dist/Fazo.ipa 1.0.0 1
# - structure: only Payload/Fazo.app at the top
# - Info.plist: bundle id, version, build, name, minimum iOS, usage descriptions, icons, launch screen
# - binary: arm64 device slice, not encrypted, no signature, no entitlements, no provisioning profile
# - re-signing: ad-hoc signs a copy with the entitlements a free Apple ID's profile carries and verifies it
set -euo pipefail
ipa="${1:?usage: check-ipa.sh <ipa> <version> <build>}"
version="${2:?}"
build="${3:?}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "ok   $*"; }

unzip -q "$ipa" -d "$work/x"
top=$(cd "$work/x" && ls -A)
[ "$top" = "Payload" ] || fail "top level is '$top', expected Payload"
apps=$(cd "$work/x/Payload" && ls -A)
[ "$apps" = "Fazo.app" ] || fail "Payload holds '$apps'"
ok "structure Payload/Fazo.app"
app="$work/x/Payload/Fazo.app"
plist="$app/Info.plist"
get() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null; }

expect() { local v; v="$(get "$1")"; [ "$v" = "$2" ] || fail "$1 = '$v', expected '$2'"; ok "$1 = $v"; }
expect CFBundleIdentifier uz.fazo.task
expect CFBundleShortVersionString "$version"
expect CFBundleVersion "$build"
expect CFBundleDisplayName Fazo
expect CFBundleExecutable Fazo
expect MinimumOSVersion 15.0
expect DTPlatformName iphoneos
expect "CFBundleSupportedPlatforms:0" iPhoneOS
expect "UIRequiredDeviceCapabilities:0" arm64
expect "UILaunchScreen:UIImageName" LaunchIcon
for key in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription NSPhotoLibraryAddUsageDescription; do
  [ -n "$(get "$key")" ] || fail "$key missing"
  ok "$key = $(get "$key")"
done
icon=$(get "CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName")
[ "$icon" = "AppIcon" ] || fail "CFBundleIconName = '$icon'"
ls "$app"/AppIcon60x60@2x.png >/dev/null 2>&1 || fail "AppIcon60x60@2x.png missing"
ok "app icon ($(ls "$app" | grep -c '^AppIcon') files + Assets.car)"
[ -f "$app/Assets.car" ] || fail "Assets.car missing"

bin="$app/Fazo"
archs=$(lipo -archs "$bin")
[ "$archs" = "arm64" ] || fail "architectures: $archs"
ok "binary arm64"
load_commands="$(otool -l "$bin")"
echo "$load_commands" | grep -A4 LC_ENCRYPTION_INFO | grep -q "cryptid 0" || fail "binary is encrypted or has no LC_ENCRYPTION_INFO"
ok "not encrypted (cryptid 0)"
platform=$(echo "$load_commands" | awk '/LC_BUILD_VERSION/{f=1} f && /platform/{print $2; exit}')
[ "$platform" = "2" ] || fail "LC_BUILD_VERSION platform $platform (2 = iOS device)"
ok "built for iOS devices"
signature="$(codesign -dv "$bin" 2>&1 || true)"
case "$signature" in
  *"not signed at all"*) ok "unsigned" ;;
  *) echo "$signature" | sed 's/^/     /'; fail "binary carries a signature" ;;
esac
[ ! -e "$app/_CodeSignature" ] || fail "_CodeSignature present"
[ ! -e "$app/embedded.mobileprovision" ] || fail "embedded.mobileprovision present"
[ -z "$(find "$app" -name '*.xcent' -o -name '*.entitlements')" ] || fail "entitlement files in bundle"
nested=$(find "$app" -mindepth 1 \( -name '*.appex' -o -name '*.framework' -o -name '*.dylib' \) | wc -l | tr -d ' ')
[ "$nested" = "0" ] || fail "nested code found ($nested): needs extra App IDs"
ok "no extensions or frameworks: one App ID"
[ -z "$(find "$app" -name '.DS_Store' -o -name '._*')" ] || fail "junk files"
size=$(du -sh "$app" | cut -f1)
ok "bundle size $size"

# Re-signing as a sideloading tool would (ad-hoc here: no certificate on CI), with the entitlements a free
# personal-team profile grants. If this validates, nothing in the bundle blocks signing.
cp -R "$app" "$work/resign.app"
cat > "$work/free.entitlements" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>application-identifier</key><string>ABCDE12345.uz.fazo.task</string>
  <key>com.apple.developer.team-identifier</key><string>ABCDE12345</string>
  <key>get-task-allow</key><true/>
  <key>keychain-access-groups</key><array><string>ABCDE12345.*</string></array>
</dict></plist>
EOF
codesign --force --sign - --entitlements "$work/free.entitlements" --timestamp=none --generate-entitlement-der "$work/resign.app"
codesign --verify --strict --deep --verbose=2 "$work/resign.app"
applied="$(codesign -d --entitlements :- "$work/resign.app" 2>/dev/null || true)"
case "$applied" in *ABCDE12345.uz.fazo.task*) ;; *) fail "entitlements not applied" ;; esac
ok "re-signs cleanly (ad-hoc + free-profile entitlements) and verifies"
echo "IPA checks passed: $ipa"
