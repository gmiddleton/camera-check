# CamCheck

A tiny macOS menu bar app that shows a mirrored webcam preview, for checking how you look before a video meeting.

- Click the webcam icon in the menu bar to open the preview.
- Click anywhere else to close it. The camera only runs while the preview is open.
- The image is mirrored, the way meeting apps show you to yourself.

## Build

Requires macOS 13 or later and the Xcode command line tools.

```bash
./build.sh
```

This produces `CamCheck.app` next to the script, ad-hoc signed.

## Run

```bash
open CamCheck.app
```

The first time you open the preview, macOS asks for camera access.

## Files

- `main.swift`: the whole app (AppKit status item, popover, AVFoundation capture).
- `Info.plist`: bundle settings, including the camera usage description and menu-bar-only mode.
- `build.sh`: compiles, bundles and signs the app.
