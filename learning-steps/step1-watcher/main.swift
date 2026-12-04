// Step 1: Clipboard Watcher
// -------------------------
// Goal: learn the one core trick every clipboard manager is built on.
//
// macOS doesn't send apps a notification when something is copied.
// Instead, the clipboard (called the "pasteboard") has a counter called
// `changeCount` that goes up by one every time anything is copied.
// So we check that counter a couple of times per second, and when it
// changes, we read the new text and save it to our history.

import AppKit  // Apple's framework for Mac apps; it gives us NSPasteboard

// Print each line right away, even when output is saved to a file.
setvbuf(stdout, nil, _IOLBF, 0)

// The system-wide clipboard. Every app copies to and pastes from this one.
let pasteboard = NSPasteboard.general

// Remember the counter's value when we start, so we only react to NEW copies.
var lastChangeCount = pasteboard.changeCount

// Our history: newest item first. We keep it small for now.
var history: [String] = []
let maxHistory = 20

// Called whenever we notice the clipboard has changed.
func handleNewCopy() {
    // Some apps (like password managers) mark what they copy as secret.
    // A good clipboard manager never saves those.
    let secretType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    if pasteboard.types?.contains(secretType) == true {
        print("🔒 Skipped a concealed item (e.g. a password)")
        return
    }

    // Try to read plain text. If someone copied an image or a file,
    // this is nil and we skip it (we only handle text in this step).
    guard let text = pasteboard.string(forType: .string) else {
        print("⏭️  Copied something that isn't text, skipping")
        return
    }

    // Ignore empty text and copying the same thing twice in a row.
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }
    if history.first == text { return }

    // If this text is already further down the list, move it to the top.
    history.removeAll { $0 == text }
    history.insert(text, at: 0)
    if history.count > maxHistory {
        history.removeLast()
    }

    printHistory()
}

func printHistory() {
    print("\n📋 Clipboard history (\(history.count) items, newest first):")
    for (index, item) in history.enumerated() {
        // Show long items on one short line so the list stays readable.
        let oneLine = item.replacingOccurrences(of: "\n", with: " ⏎ ")
        let preview = oneLine.count > 60 ? String(oneLine.prefix(60)) + "…" : oneLine
        print("  \(index + 1). \(preview)")
    }
}

// Check the clipboard every half second.
let timer = Timer(timeInterval: 0.5, repeats: true) { _ in
    if pasteboard.changeCount != lastChangeCount {
        lastChangeCount = pasteboard.changeCount
        handleNewCopy()
    }
}
RunLoop.main.add(timer, forMode: .common)

print("👀 Watching your clipboard. Copy some text anywhere (⌘C) to see it here.")
print("   Press Ctrl+C in this terminal to stop.")

// Keep the program alive forever so the timer keeps firing.
RunLoop.main.run()
