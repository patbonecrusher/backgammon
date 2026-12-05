#!/bin/zsh
# Takes the App Store screenshots on an iPhone Pro Max simulator (6.9-inch) and writes Marketing/screenshot-*.png.
#   Tools/screenshots.sh ["iPhone 17 Pro Max"]
#   Tools/screenshots.sh --duo    the folded iPhone Duo's outer display instead, to Marketing/duo-*.png
#   Tools/screenshots.sh --ipad   a 13-inch iPad instead, to Marketing/ipad-*.png
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="${1:-iPhone 17 Pro Max}"
PREFIX=screenshot DISPLAY=()
if [[ $DEVICE == --ipad ]]; then DEVICE="iPad Pro 13-inch (M5)" PREFIX=ipad; fi
if [[ $DEVICE == --duo ]]; then
    # A simulator of its own, so the one being played on is left alone. A new one starts folded: display 1 is outside.
    DEVICE="Duo Shots" PREFIX=duo DISPLAY=(--display=1)
    xcrun simctl list devices available | grep -qF "$DEVICE (" || xcrun simctl create "$DEVICE" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo >/dev/null
fi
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
    xcrun simctl io "$DEVICE" screenshot --type png "${DISPLAY[@]}" "Marketing/$PREFIX-$n.png" 2>/dev/null
    echo "==> Marketing/$PREFIX-$n.png"
}

shot 1 5 -demo midgame -demoSelect 12
shot 2 5 -demo double
shot 3 5 -demo bearoff -theme midnight
shot 4 5 -demo midgame -theme tuscany -demoSelect 7
shot 5 4 -theme classic -demo none
[[ $PREFIX != screenshot ]] || cp Marketing/screenshot-1.png Marketing/screenshot-2.png Marketing/screenshot-3.png docs/
