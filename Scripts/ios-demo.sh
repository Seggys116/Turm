#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

out=${1:-.github/assets/screenshots}
mkdir -p "$out"
bundle=com.zak-noble-clarke.TurmiOS
derived=$PWD/DerivedData-iOS

if [ -z "${SKIP_BUILD:-}" ]; then
  xcodebuild -project Turm.xcodeproj -scheme TurmiOS -configuration Debug \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" build
fi
app=$derived/Build/Products/Debug-iphonesimulator/TurmiOS.app

hub_app=/Applications/Xcode.app/Contents/Applications/DeviceHub.app
[ -d "$hub_app" ] || hub_app=$(xcode-select -p)/../Applications/DeviceHub.app
[ -d "$hub_app" ] || { echo "Device Hub was not found in the selected Xcode" >&2; exit 1; }

shots=$(mktemp -d)
trap 'rm -rf "$shots"' EXIT
swiftc -O Scripts/device-hub.swift -o "$shots/device-hub"
swiftc -O Scripts/frame-phones.swift -o "$shots/frame-phones"
hub=$shots/device-hub
frame=$shots/frame-phones
open -g "$hub_app"

simulator() {
  local name=$1 type=$2 udid
  udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin).get("devices", {}).values():
    for device in devices:
        if device.get("name") == name:
            print(device["udid"])
            sys.exit()
' "$name")
  [ -n "$udid" ] || udid=$(xcrun simctl create "$name" "$type")
  echo "$udid"
}

ready() {
  local udid=$1 container
  for _ in $(seq 1 80); do
    container=$(xcrun simctl get_app_container "$udid" "$bundle" data 2>/dev/null || true)
    if [ -n "$container" ] && [ -f "$container/Documents/demo-ready" ]; then
      return 0
    fi
    sleep 0.25
  done
  return 1
}

launch() {
  local udid=$1 screen=$2 container
  container=$(xcrun simctl get_app_container "$udid" "$bundle" data 2>/dev/null || true)
  if [ -n "$container" ]; then
    rm -f "$container/Documents/demo-ready"
  fi
  xcrun simctl launch --terminate-running-process "$udid" "$bundle" -TurmDemoScreen "$screen" >/dev/null
  ready "$udid" || { echo "The $screen demo never settled" >&2; exit 1; }
}

capture() {
  local name=$1 type=$2 screen=$3 posture=$4 file=$5 udid
  udid=$(simulator "$name" "$type")
  echo "Using $name ($udid)"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl ui "$udid" appearance dark
  xcrun simctl status_bar "$udid" override \
    --time "9:41" \
    --dataNetwork wifi \
    --wifiMode active \
    --wifiBars 3 \
    --cellularMode active \
    --cellularBars 4 \
    --batteryState charged \
    --batteryLevel 100
  xcrun simctl install "$udid" "$app"
  "$hub" show "$name"
  sleep 3
  if [ -n "$posture" ]; then
    "$hub" press "$posture"
    sleep 4
    # the inner screen stays dark after unfolding until the device goes home once
    "$hub" press Home
    sleep 2
  fi
  launch "$udid" "$screen"
  local shown=0 window
  sleep 3
  for _ in $(seq 1 15); do
    sleep 2
    window=$("$hub" window "$name" 2>/dev/null) || continue
    screencapture -x -o -l"$window" "$shots/$file" || continue
    if "$frame" --check "$shots/$file" 2>/dev/null; then
      shown=1
      break
    fi
  done
  [ "$shown" = 1 ] || { echo "Device Hub never showed $name" >&2; exit 1; }
  xcrun simctl shutdown "$udid"
  echo "Saved $shots/$file"
}

capture "Turm README iPad" com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB session "" ipad.png
capture "Turm README Duo" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo session "Partially Open" duo.png
capture "Turm README iPhone" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro ssh "" iphone.png

"$frame" "$shots/ipad.png" "$shots/duo.png" "$shots/iphone.png" "$out/ios.png"
echo "Saved $out/ios.png"
