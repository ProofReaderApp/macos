#!/bin/bash
#
# Builds ProofReader.app signed with Developer ID and packs it into a notarized DMG:
# build/ProofReader-<version>.dmg
#
# Usage: scripts/release.sh [version]
#   With a version, MARKETING_VERSION and CURRENT_PROJECT_VERSION are set to it first.
#
# Needs create-dmg (brew install create-dmg), the "Developer ID Application" certificate in the
# keychain, and notarization credentials stored under the "ProofReader" profile, made from an
# App Store Connect API key (Users and Access > Integrations > Team Keys):
#   xcrun notarytool store-credentials ProofReader --key AuthKey_<key-id>.p8 --key-id <key-id> --issuer <issuer-id>
# Set NOTARY_KEYCHAIN if that profile is not in the default keychain.

set -euo pipefail
cd "$(dirname "$0")/.."

if grep -q REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY "ProofReader/Supporting Files/Info.plist"; then
    echo "Set SUPublicEDKey in Info.plist to the public key printed by Sparkle's generate_keys first." >&2
    exit 1
fi

if [[ $# -gt 0 ]]; then
    sed -i '' -E "s/\"(MARKETING_VERSION|CURRENT_PROJECT_VERSION)\": \"[^\"]+\"/\"\1\": \"$1\"/" ProofReader.xcodeproj/project.xcproj
fi

rm -rf build

xcodebuild archive -project ProofReader.xcodeproj -scheme ProofReader \
    -destination generic/platform=macOS -archivePath build/ProofReader.xcarchive -quiet
xcodebuild -exportArchive -archivePath build/ProofReader.xcarchive \
    -exportOptionsPlist scripts/ExportOptions.plist -exportPath build/export -quiet

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/export/ProofReader.app/Contents/Info.plist)
DMG=build/ProofReader-$VERSION.dmg

mkdir build/dmg
mv build/export/ProofReader.app build/dmg/
create-dmg \
    --volname ProofReader \
    --background scripts/dmg-background.png \
    --window-size 660 420 \
    --icon-size 160 \
    --icon ProofReader.app 180 170 \
    --app-drop-link 480 170 \
    "$DMG" \
    build/dmg/

xcrun notarytool submit "$DMG" --keychain-profile ProofReader ${NOTARY_KEYCHAIN:+--keychain "$NOTARY_KEYCHAIN"} --wait
xcrun stapler staple "$DMG"

echo "$DMG"
