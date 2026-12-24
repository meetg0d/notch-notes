#!/bin/bash
# Packs dist/notch-notes-<version>.tgz for npm, with the app from dist/Notch-Notes.dmg. Needs Node.
# Both ways to install then hold the very same app.
set -euo pipefail
cd "$(dirname "$0")"

work="$(mktemp -d)"
trap 'hdiutil detach -quiet "$work/image" 2> /dev/null || true; rm -rf "$work"' EXIT
mkdir "$work/image" "$work/check"

cp -R npm "$work/package"
cp LICENSE "$work/package/"
app="$work/package/Notch Notes.app"
hdiutil attach -quiet -nobrowse -readonly -noautoopen -mountpoint "$work/image" dist/Notch-Notes.dmg
ditto "$work/image/Notch Notes.app" "$app"

# The package takes its version from the app. npm wants three numbers, so 1.0 becomes 1.0.0.
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist").0.0"
version="$(cut -d. -f1-3 <<< "$version")"
(cd "$work/package" && npm pkg set version="$version")
npm pack --silent --pack-destination dist "$work/package" > /dev/null

# npm leaves some files out by itself. A missing one would break the signature.
package="dist/notch-notes-$version.tgz"
tar -xzf "$package" -C "$work/check"
codesign --verify --strict "$work/check/package/Notch Notes.app"
echo "Built $package"
