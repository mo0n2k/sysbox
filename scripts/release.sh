#!/bin/bash
# Builds what a GitHub release needs, in <build dir>/dist: the zipped app, its
# checksum, and appcast.xml, which tells installed copies about the update.
# Signs with the key in the login keychain (account "sysbox"), or with SYSBOX_KEY_FILE.
set -euo pipefail
cd "$(dirname "$0")/.."

export SYSBOX_VERSION="${SYSBOX_VERSION:-$(cat VERSION)}"
out="${SYSBOX_BUILD_DIR:-$PWD/.build}"
site="${SYSBOX_SITE:-https://github.com/mo0n2k/sysbox/releases/download/v$SYSBOX_VERSION}"
notes="$(awk -v version="## $SYSBOX_VERSION" '$0 == version { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md)"
if [ -z "$notes" ]; then echo "CHANGELOG.md has nothing about $SYSBOX_VERSION" >&2; exit 1; fi

scripts/build-app.sh
if strings -a "$out/sysbox.app/Contents/MacOS/sysbox" | grep -F -e "$HOME" -e "$out" -e "/Users/"; then
    echo "The app contains folder names of this Mac" >&2; exit 1
fi

release="$out/dist"
mkdir -p "$release"
zip="$release/sysbox-$SYSBOX_VERSION.zip"
rm -f "$zip"
ditto -c -k --norsrc --noextattr --keepParent "$out/sysbox.app" "$zip"
(cd "$release" && shasum -a 256 "$(basename "$zip")" > "$(basename "$zip").sha256")

sign=("$out/artifacts/sparkle/Sparkle/bin/sign_update" --account sysbox)
if [ -n "${SYSBOX_KEY_FILE:-}" ]; then sign+=(--ed-key-file "$SYSBOX_KEY_FILE"); fi
signature="$("${sign[@]}" -p "$zip")"
cat > "$release/appcast.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>sysbox</title>
        <item>
            <title>$SYSBOX_VERSION</title>
            <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
            <sparkle:version>$SYSBOX_VERSION</sparkle:version>
            <sparkle:shortVersionString>$SYSBOX_VERSION</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
            <sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>
            <description sparkle:format="markdown"><![CDATA[$notes]]></description>
            <enclosure url="$site/$(basename "$zip")" length="$(stat -f %z "$zip")" type="application/octet-stream" sparkle:edSignature="$signature"/>
        </item>
    </channel>
</rss>
XML
"${sign[@]}" "$release/appcast.xml" > /dev/null
"${sign[@]}" --verify "$release/appcast.xml"
echo "Ready in $release"
ls -l "$release"
