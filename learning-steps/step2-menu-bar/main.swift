// Step 2: Menu Bar App
// --------------------
// Same clipboard-watching trick as step 1, but now the history lives in a
// 📋 icon in the menu bar (top-right of your screen) instead of Terminal.
// Click the icon to see your recent copies; click one to copy it again.
//
// New ideas in this step:
//   • NSStatusItem  – an icon in the menu bar
//   • NSMenu        – the drop-down list that appears when you click it
//   • A "class"     – a bundle of data + functions that belong together.
//                     Mac apps are usually organised around one main class,
//                     called the "app delegate", that the system talks to.

import AppKit

class ClipboardApp: NSObject, NSApplicationDelegate {
    let pasteboard = NSPasteboard.general
    var lastChangeCount = 0
    var history: [String] = []
    let maxHistory = 20

    // The menu bar icon. It must be stored here, or macOS removes it.
    var statusItem: NSStatusItem!

    // macOS calls this once, right after the app starts.
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Create the icon in the menu bar.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "📋"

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
