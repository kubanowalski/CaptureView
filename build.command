#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
target="$(uname -m)-apple-macosx14.0"
tmp=$(mktemp -d)
app="$tmp/CaptureView.app"
cache="${CAPTUREVIEW_MODULE_CACHE:-$tmp/cache}"
plutil -lint Source/Info.plist Resources/*/*.strings >/dev/null
swift -module-cache-path "$cache" Scripts/MakeIcon.swift Resources/CaptureView.png "$tmp/CaptureView.icns"
if [[ "${1:-}" = --test ]]; then
    swiftc -target "$target" -O -D CAPTUREVIEW_TESTS -module-cache-path "$cache" Source/{Audio,Diagnostics,Picture,Capture,Spatial,Performance,Direct,Support,ScreenAwake,Timing,Motion,Guide,Localization,Design}.swift Tests/main.swift -o "$tmp/Tests"
    for language in pl en; do
        "$tmp/Tests" "$language" "$PWD/Resources"
    done
    exit
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Source/Info.plist "$app/Contents"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
cp -RX Resources/*.lproj "$app/Contents/Resources/"
cp "$tmp/CaptureView.icns" "$app/Contents/Resources/"
swiftc -target "$target" -O -module-cache-path "$cache" Source/*.swift -o "$app/Contents/MacOS/CaptureView"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
if [[ "${1:-}" != --build-only ]]; then open "$app"; fi
