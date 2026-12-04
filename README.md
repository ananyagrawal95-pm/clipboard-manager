# Clipboard Manager

A small macOS menu bar app that remembers the text you copy.

- 📋 icon in the menu bar lists your last 20 copied items. Click one to copy it again.
- **⌘⇧V** in any app opens a search box. Type to filter, ↑ ↓ to pick, Return to copy.
- Text only: images and copied files are ignored, and so are passwords that password managers mark as secret.
- History is saved, so it survives restarts.
- Optional **Open at Login** from the 📋 menu.

Written in Swift with AppKit, as a single file with no Xcode project.

## Build and run

Needs macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`).

```bash
./build.sh
open "Clipboard Manager.app"
```

To install it, drag `Clipboard Manager.app` into your Applications folder.

## Project layout

| Path | What it is |
|---|---|
| `main.swift` | The whole app |
| `Info.plist` | App name, ID, and "menu bar only" setting |
| `build.sh` | Compiles `main.swift` and packages it into `Clipboard Manager.app` |
| `learning-steps/` | The app as it was built up, one step at a time |

### Learning steps

1. `step1-watcher`: prints new clipboard text in Terminal
2. `step2-menu-bar`: the 📋 menu bar icon
3. `step3-save-history`: saves history to disk
4. `step4-search`: the ⌘⇧V search box

Each step builds with `swiftc main.swift -o app && ./app`.

## Privacy note

History is saved as plain text in
`~/Library/Application Support/ClipboardManager/history.json`.
Use **Clear History** in the 📋 menu to wipe it.
