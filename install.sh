#!/bin/zsh
# Builds camera-check and copies it to /Applications. A first install also sets it to open at
# login; an update keeps the "Open at login" choice made in the app.
# Safe to run again to update an existing install.
set -euo pipefail
cd "$(dirname "$0")"

LABEL="local.camera-check"
DEST="/Applications/camera-check.app"
# Earlier versions opened the app at login with this LaunchAgent, not a login item.
OLD_PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

./build.sh

# A first install, or an update from a version with the LaunchAgent, turns "Open at login" on.
open_at_login=false
if [[ ! -d "$DEST" || -f "$OLD_PLIST" ]]; then
    open_at_login=true
fi

# Stop a running copy and remove the old LaunchAgent before replacing the app.
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$OLD_PLIST"
pkill -x camera-check 2>/dev/null || true

rm -rf "$DEST"
ditto camera-check.app "$DEST"

if $open_at_login; then
    "$DEST/Contents/MacOS/camera-check" --open-at-login on ||
        echo "Could not set it to open at login. Tick \"Open at login\" in the app instead." >&2
fi

open -g "$DEST"

echo "Installed $DEST. \"Open at login\" under the preview turns opening at login on and off."
