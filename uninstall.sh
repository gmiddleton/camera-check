#!/bin/zsh
# Removes CamCheck from /Applications and stops it opening at login.
set -euo pipefail

LABEL="local.camcheck"
DEST="/Applications/CamCheck.app"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
pkill -x CamCheck 2>/dev/null || true
rm -f "$PLIST"
rm -rf "$DEST"

echo "Removed $DEST and its login entry."
