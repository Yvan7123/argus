#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
binary_dir=$(swift build -c release --show-bin-path)
app="dist/Argus.app"
iconset=".build/AppShelf.iconset"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$iconset"
cp "$binary_dir/AppShelf" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Sources/AppShelf/Assets/Seagull.png "$app/Contents/Resources/"
cp BLUEPRINT.md Resources/app-release.json "$app/Contents/Resources/"
swift scripts/icon.swift "$iconset" Sources/AppShelf/Assets/Seagull.png
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
codesign --verify --strict "$app"