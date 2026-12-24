#!/bin/zsh
# Builds camera-check, copies it to /Applications, and sets it to open at login.
# Safe to run again to update an existing install.
set -euo pipefail
cd "$(dirname "$0")"

LABEL="local.camera-check"
DEST="/Applications/camera-check.app"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

./build.sh

# Stop a running copy and any earlier login entry before replacing them.
launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
pkill -x camera-check 2>/dev/null || true

rm -rf "$DEST"
ditto camera-check.app "$DEST"

mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/open</string>
        <string>-g</string>
        <string>$DEST</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOF

# Loading the entry also starts the app now.
launchctl bootstrap "$DOMAIN" "$PLIST"

echo "Installed $DEST and set it to open at login."
