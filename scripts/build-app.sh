#!/bin/bash
# Builds sysbox.app in release mode and signs it ad hoc.
# SYSBOX_BUILD_DIR changes where build output goes (default: .build in the repo).
# SYSBOX_VERSION, SYSBOX_BUNDLE_ID, SYSBOX_FEED and SYSBOX_PUBLIC_KEY are for scripts/test-update.py.
set -euo pipefail
cd "$(dirname "$0")/.."

version="${SYSBOX_VERSION:-$(cat VERSION)}"
id="${SYSBOX_BUNDLE_ID:-io.github.mo0n2k.sysbox}"
feed="${SYSBOX_FEED:-https://github.com/mo0n2k/sysbox/releases/latest/download/appcast.xml}"
key="${SYSBOX_PUBLIC_KEY:-$(cat Resources/update-key.pub)}"
out="${SYSBOX_BUILD_DIR:-$PWD/.build}"
flags=(-c release --scratch-path "$out" --cache-path "$out/cache")
# Keeps the builder's folders out of the app.
flags+=(-Xswiftc -file-prefix-map -Xswiftc "$PWD/=./")

swift build "${flags[@]}"
bin="$(swift build "${flags[@]}" --show-bin-path)"

app="$out/sysbox.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$app/Contents/Resources"
cp "$bin/sysbox" "$app/Contents/MacOS/sysbox"
cp Resources/AppIcon.icns LICENSE THIRD_PARTY.md "$app/Contents/Resources/"
strip -S -x "$app/Contents/MacOS/sysbox"
for path in $(otool -l "$app/Contents/MacOS/sysbox" | awk '/LC_RPATH/ { getline; getline; print $2 }' | grep '^/' | grep -v '^/usr/lib' || true); do
    install_name_tool -delete_rpath "$path" "$app/Contents/MacOS/sysbox" 2>/dev/null
done
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/sysbox" 2>/dev/null

# Sparkle without the parts that only sandboxed apps and developers need.
ditto --arch arm64 "$bin/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
sparkle="$app/Contents/Frameworks/Sparkle.framework"
rm -rf "$sparkle/XPCServices" "$sparkle/Headers" "$sparkle/PrivateHeaders" "$sparkle/Modules"
rm -rf "$sparkle/Versions/B/XPCServices" "$sparkle/Versions/B/Headers" "$sparkle/Versions/B/PrivateHeaders" "$sparkle/Versions/B/Modules"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>$id</string>
    <key>CFBundleName</key><string>sysbox</string>
    <key>CFBundleExecutable</key><string>sysbox</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$version</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>SUFeedURL</key><string>$feed</string>
    <key>SUPublicEDKey</key><string>$key</string>
    <key>SURequireSignedFeed</key><true/>
    <key>SUVerifyUpdateBeforeExtraction</key><true/>
    <key>SUEnableAutomaticChecks</key><true/>
    <key>SUScheduledCheckInterval</key><integer>86400</integer>
    <key>SUAllowsAutomaticUpdates</key><false/>
    <key>SUEnableSystemProfiling</key><false/>
</dict>
</plist>
PLIST
if [ -n "${SYSBOX_TEST_PLIST:-}" ]; then /usr/libexec/PlistBuddy -c "$SYSBOX_TEST_PLIST" "$app/Contents/Info.plist"; fi

codesign --force --sign - "$sparkle/Versions/B/Autoupdate"
codesign --force --sign - "$sparkle/Versions/B/Updater.app"
codesign --force --sign - "$sparkle"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "Built $app ($version)"
