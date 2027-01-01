# camera-check

[![Build](https://github.com/gmiddleton/camera-check/actions/workflows/build.yml/badge.svg)](https://github.com/gmiddleton/camera-check/actions/workflows/build.yml)

A tiny macOS menu bar app that shows a mirrored webcam preview, for checking how you look before a video meeting.

<img src="docs/screenshot.png" width="560" alt="The camera-check preview open under its menu bar icon, with the camera picker, the next camera button and the Open at login checkbox below the picture. The person is an illustration.">

- Click the webcam icon in the menu bar to open the preview.
- Click anywhere else to close it. The camera only runs while the preview is open.
- The image is mirrored, the way meeting apps show you to yourself.
- Pick a camera from the dropdown under the preview (built-in, external, or iPhone via Continuity Camera). The choice is remembered.
- Click the button next to the dropdown to switch to the next camera.
- Tick **Open at login** under the preview to have the app start every time you log in.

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

This builds the app, copies it to `/Applications/camera-check.app` and starts it. A first install also sets it to open at login. Run the script again to update after changing the source; macOS may then ask for camera access again, because each build is signed afresh.

### Open at login

The **Open at login** checkbox under the preview turns this on and off. The app is then listed in System Settings → General → Login Items, where it can be turned off too. An update keeps your choice.

Versions before the checkbox used a login entry at `~/Library/LaunchAgents/local.camera-check.plist`. `install.sh` removes that file and turns **Open at login** on in its place.

The setting can also be changed from a script:

```bash
/Applications/camera-check.app/Contents/MacOS/camera-check --open-at-login on   # or off, or status
```

### Uninstall

To remove the app and its login item:

```bash
./uninstall.sh
```

## Files

- `main.swift`: the whole app (AppKit status item, popover, AVFoundation capture, login item).
- `Info.plist`: bundle settings, including the camera usage description and menu-bar-only mode.
- `build.sh`: compiles, bundles and signs the app.
- `install.sh`: builds, installs to `/Applications`, and on a first install sets the app to open at login.
- `uninstall.sh`: removes the installed app and its login item.
- `docs/screenshot.png`: the picture at the top of this page.

## License

MIT. See [LICENSE](LICENSE).
