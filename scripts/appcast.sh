#!/bin/bash
#
# Signs a release DMG with the Sparkle EdDSA key and writes build/appcast.xml, a feed with that one
# release. The feed is uploaded to the GitHub release next to the DMG, and the app reads it from
# https://github.com/<repo>/releases/latest/download/appcast.xml (SUFeedURL in Info.plist).
#
# Usage: scripts/appcast.sh <version> <dmg> [release notes]
#
# Needs:
#   SPARKLE_BIN       the bin folder of the Sparkle distribution (Sparkle-<version>.tar.xz), for sign_update
#   SPARKLE_KEY_FILE  the private EdDSA key, exported with: generate_keys -x <file> (CI)
#                     Without it, the key is read from the keychain, under SPARKLE_ACCOUNT
#                     (default: proofreader), as stored by: generate_keys --account proofreader
#   GITHUB_REPOSITORY owner/repo the release is published to (set by GitHub Actions)

set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$1
DMG=$2
NOTES=${3:-}
REPO=${GITHUB_REPOSITORY:-ProofReaderApp/macos}

project_setting() {
    sed -n -E "s/.*\"$1\": \"([^\"]+)\".*/\1/p" ProofReader.xcodeproj/project.xcproj | head -1
}

BUILD=$(project_setting CURRENT_PROJECT_VERSION)
MIN_OS=$(project_setting MACOSX_DEPLOYMENT_TARGET)

if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
    KEY_ARGS=(--ed-key-file "$SPARKLE_KEY_FILE")
else
    KEY_ARGS=(--account "${SPARKLE_ACCOUNT:-proofreader}")
fi

SIGNATURE=$("$SPARKLE_BIN/sign_update" "${KEY_ARGS[@]}" "$DMG")

NOTES_HTML=$(printf '%s\n' "$NOTES" \
    | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' \
    | awk 'NF { printf "<p>%s</p>", $0 }')

cat > build/appcast.xml <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>ProofReader</title>
        <item>
            <title>Version $VERSION</title>
            <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
            <sparkle:version>$BUILD</sparkle:version>
            <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>$MIN_OS</sparkle:minimumSystemVersion>
            <description><![CDATA[$NOTES_HTML]]></description>
            <enclosure url="https://github.com/$REPO/releases/download/v$VERSION/$(basename "$DMG")" $SIGNATURE type="application/octet-stream"/>
        </item>
    </channel>
</rss>
EOF

echo build/appcast.xml
