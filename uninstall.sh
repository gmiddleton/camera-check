#!/bin/zsh
# Removes camera-check from /Applications and stops it opening at login.
set -euo pipefail

LABEL="local.camera-check"
DEST="/Applications/camera-check.app"
# Earlier versions opened the app at login with this LaunchAgent, not a login item.
OLD_PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

# The login item has to be removed by the app itself, while it still exists.
if [[ -x "$DEST/Contents/MacOS/camera-check" ]]; then
    "$DEST/Contents/MacOS/camera-check" --open-at-login off 2>/dev/null || true
fi
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$OLD_PLIST"
pkill -x camera-check 2>/dev/null || true
rm -rf "$DEST"

echo "Removed $DEST and its login item."
