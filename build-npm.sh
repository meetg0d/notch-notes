#!/bin/bash
# Packs the npm package into dist/, with the app from dist/Notch-Notes.dmg. Needs Node.
# Every way to install then holds the very same app.
#
#   ./build-npm.sh          for npmjs.com
#   ./build-npm.sh github   for GitHub Packages, where names start with the owner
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
settings=(version="$version")
if [ "${1:-}" = github ]; then
  settings+=(name=@meetg0d/notch-notes publishConfig.registry=https://npm.pkg.github.com)
  mv "$work/package/github.md" "$work/package/README.md"
fi
(cd "$work/package" && npm pkg set "${settings[@]}")
package="dist/$(npm pack --silent --pack-destination dist "$work/package")"

# npm leaves some files out by itself. A missing one would break the signature.
tar -xzf "$package" -C "$work/check"
codesign --verify --strict "$work/check/package/Notch Notes.app"
echo "Built $package"
