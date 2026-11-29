#!/bin/zsh
# Archive the iPhone app and upload it to App Store Connect.
#
#   Tools/release.sh              archive, export, upload
#   Tools/release.sh --no-upload  stop after exporting build/Backgammon.ipa
#
# Needs: xcodegen, an Apple Distribution certificate, and TEAM_ID / ASC_KEY_ID / ASC_ISSUER_ID in
# ~/.config/mac-app-kit/defaults.env or ./.release.env, with the key at ~/.appstoreconnect/private_keys/AuthKey_<id>.p8.
set -euo pipefail
cd "$(dirname "$0")/.."
for f in "$HOME/.config/mac-app-kit/defaults.env" ./.release.env; do [[ -f $f ]] && source "$f"; done
: "${TEAM_ID:?set TEAM_ID}" "${ASC_KEY_ID:?set ASC_KEY_ID}" "${ASC_ISSUER_ID:?set ASC_ISSUER_ID}"
KEY="$HOME/.appstoreconnect/private_keys/AuthKey_$ASC_KEY_ID.p8"
AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$KEY" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")

swift test
App/generate.sh
rm -rf build/Backgammon.xcarchive build/export
echo "==> Archiving"
xcodebuild -project App/Backgammon.xcodeproj -scheme Backgammon -configuration Release -destination 'generic/platform=iOS' \
    -archivePath build/Backgammon.xcarchive "${AUTH[@]}" archive | tail -3

METHOD=app-store-connect DESTINATION=upload
[[ ${1:-} == --no-upload ]] && DESTINATION=export
cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>method</key><string>$METHOD</string>
    <key>destination</key><string>$DESTINATION</string>
    <key>teamID</key><string>$TEAM_ID</string>
    <key>signingStyle</key><string>automatic</string>
</dict></plist>
PLIST
echo "==> ${DESTINATION:u}"
xcodebuild -exportArchive -archivePath build/Backgammon.xcarchive -exportPath build/export -exportOptionsPlist build/ExportOptions.plist "${AUTH[@]}" | tail -3
[[ $DESTINATION == export ]] && cp build/export/*.ipa build/Backgammon.ipa && echo "==> build/Backgammon.ipa"
echo "==> Done. Next: Tools/asc.py all, then Tools/asc.py submit"
