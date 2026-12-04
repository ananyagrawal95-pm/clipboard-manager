// Step 3: Save History to Disk
// ----------------------------
// Same menu bar app as step 2, but now your history survives quitting
// and restarting. Every time the list changes we write it to a file;
// when the app starts we read that file back in.
//
// New ideas in this step:
//   • JSON          – a simple text format for saving data. Our list
//                     ["hello", "world"] is stored exactly like that.
//   • JSONEncoder / JSONDecoder – turn a Swift list into JSON and back.
//   • FileManager   – Apple's tool for finding folders and creating them.
//   • do / try / catch – how Swift handles things that can fail,
//                     like reading a file that doesn't exist yet.
//
// The file lives at:
//   ~/Library/Application Support/ClipboardManager/history.json
// "Application Support" is the standard place for Mac apps to keep data.
// (In Finder: Go menu → hold Option → Library → Application Support.)

import AppKit

// Prints right away, so you see messages in Terminal immediately.
setvbuf(stdout, nil, _IOLBF, 0)

class ClipboardApp: NSObject, NSApplicationDelegate {
    let pasteboard = NSPasteboard.general
    var lastChangeCount = 0
    var history: [String] = []
    let maxHistory = 20

    // The menu bar icon. It must be stored here, or macOS removes it.
    var statusItem: NSStatusItem!

    // Where the history file lives. "lazy var" means: work this out the
    // first time it's used, then remember the answer.
    lazy var historyFile: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory,
                                                  in: .userDomainMask)[0]
        let folder = appSupport.appendingPathComponent("ClipboardManager")
        // Make the folder if it isn't there yet. "try?" = ignore errors.
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("history.json")
    }()

    // macOS calls this once, right after the app starts.
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Create the icon in the menu bar.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "📋"

        loadHistory()
        lastChangeCount = pasteboard.changeCount
        rebuildMenu()

        // Check the clipboard every half second, like in step 1.
        // "#selector(checkClipboard)" means: call the function named checkClipboard.
        Timer.scheduledTimer(timeInterval: 0.5, target: self,
                             selector: #selector(checkClipboard),
                             userInfo: nil, repeats: true)
    }

    @objc func checkClipboard() {
        if pasteboard.changeCount == lastChangeCount { return }
        lastChangeCount = pasteboard.changeCount

        // Skip passwords and other items apps mark as secret.
        let secretType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        if pasteboard.types?.contains(secretType) == true { return }

        // Only text for now.
        guard let text = pasteboard.string(forType: .string) else { return }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }

        addToHistory(text)
    }

    func addToHistory(_ text: String) {
        // Move repeats to the top instead of storing them twice.
        history.removeAll { $0 == text }
        history.insert(text, at: 0)
        if history.count > maxHistory {
            history.removeLast()
        }
        rebuildMenu()
        saveHistory()
    }

    // Read the saved list from disk (if there is one).
    func loadHistory() {
        do {
            let data = try Data(contentsOf: historyFile)
            history = try JSONDecoder().decode([String].self, from: data)
            history = Array(history.prefix(maxHistory))
            print("📂 Loaded \(history.count) saved items")
        } catch {
            // First run: no file yet. That's fine, start with an empty list.
            print("📂 No saved history yet, starting fresh")
        }
    }

    // Write the whole list to disk. Small list, so this is instant.
    func saveHistory() {
        do {
            let data = try JSONEncoder().encode(history)
            // ".atomic" writes to a temp file first, then swaps it in,
            // so a crash mid-save can't leave you with a half-written file.
            try data.write(to: historyFile, options: .atomic)
        } catch {
            print("⚠️ Couldn't save history: \(error)")
        }
    }

    // Throw away the old menu and build a fresh one from the history list.
    func rebuildMenu() {
        let menu = NSMenu()

        if history.isEmpty {
            let empty = NSMenuItem(title: "Nothing copied yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false  // greyed out, can't be clicked
            menu.addItem(empty)
        }

        for (index, text) in history.enumerated() {
            let item = NSMenuItem(title: preview(of: text),
                                  action: #selector(copyItem(_:)),
                                  keyEquivalent: "")
            item.target = self
            item.tag = index         // remember which history item this is
            item.toolTip = text      // hover to see the full text
            menu.addItem(item)
        }

        menu.addItem(NSMenuItem.separator())

        let clear = NSMenuItem(title: "Clear History", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = !history.isEmpty
        menu.addItem(clear)

        // ⌘Q while the menu is open also quits.
        let quit = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
    }

    // Turn long or multi-line text into one short line for the menu.
    func preview(of text: String) -> String {
        let oneLine = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ⏎ ")
        return oneLine.count > 50 ? String(oneLine.prefix(50)) + "…" : oneLine
    }

    // Runs when you click an item in the menu: put it back on the clipboard.
    @objc func copyItem(_ sender: NSMenuItem) {
        let text = history[sender.tag]
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        // The next timer check will see this copy and move it to the top.
    }

    @objc func clearHistory() {
        history.removeAll()
        rebuildMenu()
        saveHistory()
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }
}

// --- Start the app ---
let app = NSApplication.shared
let delegate = ClipboardApp()
app.delegate = delegate
// ".accessory" = menu bar only: no Dock icon, no main window.
app.setActivationPolicy(.accessory)
app.run()
