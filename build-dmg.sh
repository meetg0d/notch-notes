#!/bin/bash
# Builds dist/Notch-Notes.dmg. Needs Xcode 26 and uv.
set -euo pipefail
cd "$(dirname "$0")"

dmg="dist/Notch-Notes.dmg"
# "-" needs no certificate, but people then have to allow the app in System Settings the first time they open it.
identity="${SIGN_IDENTITY:--}"

# The app is put together out of sight, so a build never replaces a copy that is running.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/Notch Notes.app"

swift build -c release --arch arm64
mkdir -p dist "$app/Contents/MacOS" "$app/Contents/Resources"
cp Packaging/Info.plist "$app/Contents/"
cp "$(swift build -c release --arch arm64 --show-bin-path)/NotchNotes" "$app/Contents/MacOS/"
# Debug symbols would only tell the world which folders this was built in.
strip -Sx "$app/Contents/MacOS/NotchNotes"

swift Packaging/icon.swift "$work/AppIcon.iconset"
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

codesign --force --options runtime --sign "$identity" "$app"
codesign --verify --strict "$app"

rm -f "$dmg"
uvx --quiet dmgbuild@1.6.5 -s Packaging/dmg.py -D app="$app" "Notch Notes" "$dmg"
echo "Built $dmg"
