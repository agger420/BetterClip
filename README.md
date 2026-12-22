# BetterClip

A better clipping tool for macOS, allowing you to clip and then paste the image directly.

![Preview](https://github.com/agger420/BetterClip/blob/main/assets/demo.gif)

## Features

- Lives in the macOS menu bar (no Dock icon)
- Global hotkey capture (`[Shift + Command + S]`)
- Copies screenshots straight to the clipboard
- Clickable preview thumbnail 
- Built with pure Swift/AppKit — no external dependencies or Xcode project required

## Requirements

- macOS
- [Xcode Command Line Tools](https://developer.apple.com/xcode/resources/) (only needed when building from source)

## Installation

### Option 1: Download from Releases
1. Open the [Releases](https://github.com/agger420/BetterClip/releases) page and expand **Assets** on the latest release.
2. Download **`BetterClip.app.zip`** — skip `Source code (zip)` and `Source code (tar.gz)`, which only contain raw source files for developers.
3. Double-click to unzip and drag `BetterClip.app` into `/Applications`.
4. Open **BetterClip**. Because the app is not signed with an Apple Developer ID, macOS may block it on first launch—go to **System Settings → Privacy & Security** and click **Open Anyway**.

### Option 2: Build from Source
Clone the repository and compile it with `swiftc`:

```bash
git clone [https://github.com/agger420/BetterClip.git](https://github.com/agger420/BetterClip.git)
cd BetterClip
mkdir -p /Applications/BetterClip.app/Contents/MacOS \
  && swiftc BetterClip.swift -o /Applications/BetterClip.app/Contents/MacOS/BetterClip \
  && cp Info.plist /Applications/BetterClip.app/Contents/Info.plist \
  && open /Applications/BetterClip.app
```

*(If you open the folder in VS Code, you can also press `Shift + Command + B` to build and launch using the included `.vscode/tasks.json`.)*

## Required Permissions

On first capture, macOS needs screen recording access for BetterClip:

1. Open **System Settings → Privacy & Security → Screen & System Audio Recording**.
2. Enable **BetterClip** (or add `/Applications/BetterClip.app` manually if it isn't listed).

> **Note for developers:** Recompiling locally changes the app binary's signature, so macOS may require removing and re-adding BetterClip in Screen Recording settings after a rebuild.

## Project Structure

```text
BetterClip/
├── BetterClip.swift       # App source code
├── Info.plist             # App bundle metadata (menu-bar-only config)
├── .vscode/tasks.json     # VS Code build-and-run task
└── .gitignore
```

## License

MIT *(or replace with your preferred license)*
