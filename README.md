# camera-check

[![Build](https://github.com/gmiddleton/camera-check/actions/workflows/build.yml/badge.svg)](https://github.com/gmiddleton/camera-check/actions/workflows/build.yml)

A tiny macOS menu bar app that shows a mirrored webcam preview, for checking how you look before a video meeting.

- Click the webcam icon in the menu bar to open the preview.
- Click anywhere else to close it. The camera only runs while the preview is open.
- The image is mirrored, the way meeting apps show you to yourself.
- Pick a camera from the dropdown under the preview (built-in, external, or iPhone via Continuity Camera). The choice is remembered.

## Build

Requires macOS 13 or later and the Xcode command line tools.

```bash
./build.sh
```

This produces `camera-check.app` next to the script, ad-hoc signed.

## Run

```bash
open camera-check.app
```

The first time you open the preview, macOS asks for camera access.

## Install

To keep it in the menu bar permanently:

```bash
./install.sh
```

This builds the app, copies it to `/Applications/camera-check.app`, and adds a login entry at `~/Library/LaunchAgents/local.camera-check.plist` so it opens every time you log in. It also starts the app straight away. Run it again to update after changing the source; macOS may then ask for camera access again, because each build is signed afresh.

To remove the app and its login entry:

```bash
./uninstall.sh
```

## Files

- `main.swift`: the whole app (AppKit status item, popover, AVFoundation capture).
- `Info.plist`: bundle settings, including the camera usage description and menu-bar-only mode.
- `build.sh`: compiles, bundles and signs the app.
- `install.sh`: builds, installs to `/Applications`, and sets the app to open at login.
- `uninstall.sh`: removes the installed app and its login entry.

## License

MIT. See [LICENSE](LICENSE).
