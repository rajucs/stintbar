#!/bin/sh
# Makes build/Wickmeter-<version>.zip (universal). It publishes nothing.
# With SIGN_ID and NOTARY_PROFILE set, the app is signed and notarized
# (create the profile once: xcrun notarytool store-credentials <name>).
set -eu
cd "$(dirname "$0")/.."
ARCHS="arm64 x86_64" sh scripts/build-app.sh
app=build/Wickmeter.app
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
zip="build/Wickmeter-$version.zip"
pack() { rm -f "$zip"; ditto -c -k --norsrc --noextattr --keepParent "$app" "$zip"; }
pack
if [ -n "${SIGN_ID:-}" ] && [ -n "${NOTARY_PROFILE:-}" ]; then
    xcrun notarytool submit "$zip" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"   # fails if Apple rejected the app
    pack
else
    echo "NOT notarized: macOS will warn people who download this."
fi
shasum -a 256 "$zip"
