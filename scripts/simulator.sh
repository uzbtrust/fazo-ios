#!/usr/bin/env bash
# Creates and boots a fresh iPhone simulator for the smoke test and prints its UDID.
#   UDID=$(scripts/simulator.sh "iPhone 18 Pro")
# Uses the newest installed iOS runtime. Software keyboard on (so the keyboard test sees a real keyboard),
# light appearance, a tidy status bar for screenshots.
set -euo pipefail
model="${1:-iPhone 18 Pro}"

devicetype=$(xcrun simctl list devicetypes -j | jq -r --arg m "$model" '.devicetypes[] | select(.name == $m) | .identifier' | head -1)
if [ -z "$devicetype" ]; then
  echo "no device type '$model'; available:" >&2
  xcrun simctl list devicetypes | grep -i iphone >&2
  exit 1
fi
# The newest iOS runtime that supports this model (some images also carry device-specific runtimes).
runtime=$(xcrun simctl list runtimes available -j | jq -r --arg d "$devicetype" '
  [.runtimes[] | select(.platform == "iOS") | select([.supportedDeviceTypes[]?.identifier] | index($d))]
  | sort_by(.version | split(".") | map(tonumber)) | last | .identifier')
if [ -z "$runtime" ] || [ "$runtime" = "null" ]; then
  echo "no iOS runtime supports $devicetype" >&2
  xcrun simctl list runtimes >&2
  exit 1
fi
echo "runtime=$runtime devicetype=$devicetype" >&2

defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
udid=$(xcrun simctl create "Fazo CI" "$devicetype" "$runtime")
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b >&2
xcrun simctl ui "$udid" appearance light
xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 >&2 || true
echo "$udid"
