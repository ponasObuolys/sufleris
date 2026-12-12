#!/bin/bash
set -eu
src="$(cd "$(dirname "$0")" && pwd)"
app="${1:-$PWD/Sufleris.app}"
build="$PWD/build"
mkdir -p "$build" "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$src/Info.plist" "$app/Contents/"
cp "$src/AppIcon.icns" "$app/Contents/Resources/"
dest="$app/Contents/MacOS/balsas" . "$src/engine.sh"
swiftc -module-cache-path "$build/cache" -O -target arm64-apple-macos14.0 "$src"/*.swift -o "$app/Contents/MacOS/Sufleris"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
