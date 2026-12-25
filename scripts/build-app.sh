#!/bin/sh
# Builds build/Wickmeter.app.
#   build-app.sh           for this Mac, ad-hoc signed
#   build-app.sh install   also copies it to /Applications (needed for a lasting launch at login)
# Environment: ARCHS="arm64 x86_64" for a universal build, SIGN_ID="Developer ID Application: …" to sign for release.
set -eu
cd "$(dirname "$0")/.."
version=0.3.1

flags=""
for arch in ${ARCHS:-}; do flags="$flags --arch $arch"; done
swift build -c release --product Wickmeter $flags
app=build/Wickmeter.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release $flags --show-bin-path)/Wickmeter" "$app/Contents/MacOS/Wickmeter"
strip -S "$app/Contents/MacOS/Wickmeter"   # the debug map holds paths of the build machine
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.github.rajucs.wickmeter</string>
    <key>CFBundleName</key><string>Wickmeter</string>
    <key>CFBundleExecutable</key><string>Wickmeter</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>4</string>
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
    pkill -x Wickmeter || true
    pkill -x Stintbar || true   # the name before 0.3
    # Wait until it is gone, or `open` right after this fails with error -600.
    for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x Wickmeter >/dev/null || break; sleep 0.5; done
    rm -rf /Applications/Wickmeter.app
    cp -R "$app" /Applications/Wickmeter.app
    echo "Installed /Applications/Wickmeter.app"
fi
