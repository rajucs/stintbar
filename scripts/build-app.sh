#!/bin/sh
# Builds build/Stintbar.app.
#   build-app.sh           for this Mac, ad-hoc signed
#   build-app.sh install   also copies it to /Applications (needed for a lasting launch at login)
# Environment: ARCHS="arm64 x86_64" for a universal build, SIGN_ID="Developer ID Application: …" to sign for release.
set -eu
cd "$(dirname "$0")/.."
version=0.2.0

flags=""
for arch in ${ARCHS:-}; do flags="$flags --arch $arch"; done
swift build -c release --product Stintbar $flags
app=build/Stintbar.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release $flags --show-bin-path)/Stintbar" "$app/Contents/MacOS/Stintbar"
strip -S "$app/Contents/MacOS/Stintbar"   # the debug map holds paths of the build machine
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.github.rajucs.stintbar</string>
    <key>CFBundleName</key><string>Stintbar</string>
    <key>CFBundleExecutable</key><string>Stintbar</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>2</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
if [ -n "${SIGN_ID:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$app"
else
    codesign --force --sign - "$app"
fi
echo "Built $app"

if [ "${1:-}" = install ]; then
    pkill -x Stintbar || true
    # Wait until it is gone, or `open` right after this fails with error -600.
    for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x Stintbar >/dev/null || break; sleep 0.5; done
    rm -rf /Applications/Stintbar.app
    cp -R "$app" /Applications/Stintbar.app
    echo "Installed /Applications/Stintbar.app"
fi
