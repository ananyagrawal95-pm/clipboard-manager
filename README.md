# Clipboard Manager

A small macOS menu bar app that remembers the text I copy. My first vibe-coding project.

No live link: it's a Mac app you build and run locally (see below).

## Problem

Once I copied something new, the old item was gone. I wanted everything I copy on my laptop saved and easy to get back.

## Who it's for

Me, on my Mac.

## What it does

<img src="screenshots/search.png" alt="The ⌘⇧V search box listing recent copied text" width="520">

*The ⌘⇧V search box, filled with test text.*

- The 📋 icon in the menu bar lists your last 20 copied items. Click one to copy it again.
- **⌘⇧V** in any app opens a search box. Type to filter, ↑ ↓ to pick, Return to copy.
- History is saved to disk, so it survives restarts. **Clear History** wipes it.
- Optional **Open at Login**.

## Product decisions

1. **Skip passwords.** Items that password managers mark as secret are never saved, so the history doesn't become a list of my passwords.
2. **Text only, last 20 items.** Copied images and files are skipped, and only the 20 most recent items are kept. This keeps the menu short enough to scan, and keeps the saved history file small: one screenshot can be several megabytes.
3. **A shortcut that needs no special permissions.** ⌘⇧V uses an older Apple API (Carbon) because it works in every app without asking for special permissions.
4. **Built in small steps to learn.** The [`learning-steps/`](learning-steps) folder keeps each stage: watch the clipboard → menu bar icon → save history → search box. The final app is one Swift file with no Xcode project.

## Built with

- Swift and AppKit, in a single file (`main.swift`)
- Built with Apple's Command Line Tools and a small `build.sh`, no Xcode project

I built this with Claude (Claude Code). I made the product calls and tested it; Claude wrote the code.

## Build and run

Needs macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`).

```bash
./build.sh
open "Clipboard Manager.app"
```

To install it, drag `Clipboard Manager.app` into your Applications folder.

**Privacy note:** history is saved as plain text in `~/Library/Application Support/ClipboardManager/history.json`.

### Learning steps

1. `step1-watcher`: prints new clipboard text in Terminal
2. `step2-menu-bar`: the 📋 menu bar icon
3. `step3-save-history`: saves history to disk
4. `step4-search`: the ⌘⇧V search box

Each step builds with `swiftc main.swift -o app && ./app`.
