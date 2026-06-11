# qrtool

A macOS **menu bar** app for working with QR codes. Click the menu-bar icon to
open a popover that lets you:

- **Generate** — type any text or URL, hit **Send**, and get a QR code you can
  **Copy** (as an image, to the clipboard) or **Save** (as a PNG).
- **Scan** — three ways to read a QR code:
  - **Capture screen region** — interactively select any part of your screen;
    if it contains a QR code, the decoded text is shown with a **Copy** button.
  - **Drop an image** — drag a PNG/JPG/etc. onto the drop zone to decode it.

The app runs as a menu-bar accessory (`LSUIElement`) — no Dock icon, no window
in the app switcher. It auto-hides when it loses focus, like a native popover.

## Requirements

- macOS (the app targets macOS first; screen capture uses the built-in
  `screencapture` tool).
- Flutter 3.38+ with the macOS desktop toolchain (Xcode).

## Run / build

```sh
flutter pub get
flutter run -d macos          # debug run
flutter build macos           # release build → build/macos/Build/Products/Release/qrtool.app
```

> **Note:** This repo can be edited on any platform, but it can only be built
> and run on macOS because of the macOS-specific menu-bar and screen-capture
> integration.

### Permissions

The first time you use **Capture screen region**, macOS will prompt for
**Screen Recording** permission (System Settings → Privacy & Security → Screen
Recording). Grant it to qrtool and re-try the capture.

The app sandbox is disabled (see `macos/Runner/*.entitlements`) so the app can
launch `screencapture` and read/write files freely. This is appropriate for a
personal tool; it is not configured for Mac App Store distribution.

## Project layout

```
lib/
  main.dart                 # app entry, menu-bar tray + popover window management
  services/
    qr_image.dart           # render text → QR PNG bytes (copy/save)
    qr_decoder.dart         # decode QR from image bytes (zxing2)
    screen_capture.dart     # interactive macOS screen-region capture
  widgets/
    generate_panel.dart     # text input → QR + Copy/Save
    scan_panel.dart         # capture button + drop zone + result/Copy
assets/
  tray_icon.png             # menu-bar template icon
```

## Key dependencies

| Package          | Purpose                                  |
| ---------------- | ---------------------------------------- |
| `tray_manager`   | menu-bar (system tray) icon + menu       |
| `window_manager` | frameless popover window positioning     |
| `screen_retriever` | cursor/screen geometry for positioning |
| `qr_flutter`     | QR code generation                       |
| `zxing2` + `image` | QR decoding from images                |
| `desktop_drop`   | drag-and-drop image files                |
| `pasteboard`     | copy QR image to the clipboard           |
| `file_selector`  | native save dialog                       |

## Tests

```sh
flutter test
```

Covers the decode pipeline (including a real QR PNG fixture) and basic API
surface.
