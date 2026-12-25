#!/bin/bash
# Builds sysbox.app in release mode and signs it ad hoc.
# SYSBOX_BUILD_DIR changes where build output goes (default: .build in the repo).
set -euo pipefail
cd "$(dirname "$0")/.."

version="0.1.0"
out="${SYSBOX_BUILD_DIR:-$PWD/.build}"
flags=(-c release --scratch-path "$out" --cache-path "$out/cache")

swift build "${flags[@]}"
binary="$(swift build "${flags[@]}" --show-bin-path)/sysbox"

app="$out/sysbox.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$binary" "$app/Contents/MacOS/sysbox"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>io.github.mo0n2k.sysbox</string>
    <key>CFBundleName</key><string>sysbox</string>
    <key>CFBundleExecutable</key><string>sysbox</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$version</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
