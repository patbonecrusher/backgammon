#!/bin/zsh
# Takes the App Store screenshots on an iPhone Pro Max simulator (6.9-inch) and writes Marketing/screenshot-*.png.
#   Tools/screenshots.sh ["iPhone 17 Pro Max"]
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="${1:-iPhone 17 Pro Max}"
APP=.build/xcode/Build/Products/Debug-iphonesimulator/Backgammon.app
ID=com.patlaplante.Backgammon

# Use the first available simulator of that name (there can be one per installed iOS version).
UDID=$(xcrun simctl list devices available | grep -F "$DEVICE (" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F-]{27}')
[[ -n $UDID ]] || { echo "error: no available simulator named $DEVICE" >&2; exit 1 }
DEVICE=$UDID

App/generate.sh
xcodebuild -project App/Backgammon.xcodeproj -scheme Backgammon -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath .build/xcode build | grep -E "error:|BUILD"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" >/dev/null
xcrun simctl status_bar "$DEVICE" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$DEVICE" "$APP"

shot() {  # shot <number> <seconds to wait> <launch arguments…>
    local n=$1 wait=$2; shift 2
    xcrun simctl terminate "$DEVICE" $ID 2>/dev/null || true
    xcrun simctl launch "$DEVICE" $ID "$@" >/dev/null
    sleep $wait
    xcrun simctl io "$DEVICE" screenshot --type png "Marketing/screenshot-$n.png" 2>/dev/null
    echo "==> Marketing/screenshot-$n.png"
}

shot 1 5 -demo midgame -demoSelect 12
shot 2 5 -demo double
shot 3 5 -demo bearoff -theme midnight
shot 4 5 -demo midgame -theme tuscany -demoSelect 7
shot 5 4 -theme classic -demo none
cp Marketing/screenshot-1.png Marketing/screenshot-2.png Marketing/screenshot-3.png docs/
