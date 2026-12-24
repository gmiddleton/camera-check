#!/bin/zsh
# Removes camera-check from /Applications and stops it opening at login.
set -euo pipefail

LABEL="local.camera-check"
DEST="/Applications/camera-check.app"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
pkill -x camera-check 2>/dev/null || true
rm -f "$PLIST"
rm -rf "$DEST"

echo "Removed $DEST and its login entry."
