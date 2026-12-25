#!/bin/zsh
# Builds camera-check.app next to this script.
set -euo pipefail
cd "$(dirname "$0")"

APP="camera-check.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp Info.plist "$APP/Contents/Info.plist"
swiftc -O main.swift -o "$APP/Contents/MacOS/camera-check" -framework AppKit -framework AVFoundation -framework ServiceManagement
codesign --force --sign - "$APP"
echo "Built $PWD/$APP"
