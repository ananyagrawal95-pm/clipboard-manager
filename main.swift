// Step 5: A Real Mac App
// ----------------------
// Same features as step 4, but packaged as "Clipboard Manager.app" so you
// can double-click it like any other app, with no Terminal needed.
// Build it with:  ./build.sh
//
// New in this step:
//   • Text only, strictly: copied images and files are now skipped too.
//   • "Open at Login" in the 📋 menu, so it starts when you log in.
//     (Uses SMAppService from Apple's ServiceManagement framework.)
//   • Info.plist + build.sh, which wrap the program into a .app bundle.
//
// Ideas from step 4:
//   • A global hotkey – a shortcut that works even when our app isn't in
//                       front. We use an old but reliable Apple API called
//                       "Carbon" for this, because it needs no special
//                       permissions.
//   • NSPanel        – a small floating window (like Spotlight's).
//   • NSSearchField  – the text box you type in.
//   • NSTableView    – the scrollable list of results.
//   • Delegates      – objects that a window/list/text box "asks" what to do
//                      ("how many rows?", "the user pressed ↓, what now?").

import AppKit
import Carbon.HIToolbox  // for the global hotkey
import ServiceManagement // for "Open at Login"

// Prints right away, so you see messages in Terminal immediately.
setvbuf(stdout, nil, _IOLBF, 0)

// Turn long or multi-line text into one short line for display.
// It's outside any class so both the menu and the search box can use it.
func preview(of text: String, maxLength: Int = 50) -> String {
    let oneLine = text
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: "\n", with: " ⏎ ")
    return oneLine.count > maxLength ? String(oneLine.prefix(maxLength)) + "…" : oneLine
}

// MARK: - The main app (same as step 3, plus the hotkey)

class ClipboardApp: NSObject, NSApplicationDelegate {
    let pasteboard = NSPasteboard.general
    var lastChangeCount = 0
    var history: [String] = []
    let maxHistory = 20

    var statusItem: NSStatusItem!
    let searchBox = SearchBox()          // the ⌘⇧V popup (see below)
    var hotKeyRef: EventHotKeyRef?       // keeps our hotkey registered

    lazy var historyFile: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory,
                                                  in: .userDomainMask)[0]
        let folder = appSupport.appendingPathComponent("ClipboardManager")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("history.json")
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "📋"

        searchBox.app = self   // let the search box read our history
        loadHistory()
        lastChangeCount = pasteboard.changeCount
        rebuildMenu()
        registerHotKey()

        Timer.scheduledTimer(timeInterval: 0.5, target: self,
                             selector: #selector(checkClipboard),
                             userInfo: nil, repeats: true)
    }

    // --- The global hotkey ---
    // Step A: tell macOS "when any of our hotkeys is pressed, run this code".
    // Step B: register ⌘⇧V as one of our hotkeys.
    func registerHotKey() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        // Carbon is old C code and can't hold Swift objects directly, so we
        // pass a raw pointer to ourselves and turn it back into `app` below.
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            let app = Unmanaged<ClipboardApp>.fromOpaque(userData!).takeUnretainedValue()
            MainActor.assumeIsolated { app.showSearch() }
            return noErr
        }, 1, &eventType, selfPointer, nil)

        let hotKeyID = EventHotKeyID(signature: OSType(0x434C_4950), id: 1)  // "CLIP"
        let status = RegisterEventHotKey(UInt32(kVK_ANSI_V),
                                         UInt32(cmdKey | shiftKey),
                                         hotKeyID, GetApplicationEventTarget(),
                                         0, &hotKeyRef)
        if status == noErr {
            print("⌨️  Press ⌘⇧V in any app to search your clipboard history")
        } else {
            print("⚠️ Couldn't use ⌘⇧V, another app may already be using it")
        }
    }

    @objc func showSearch() {
        searchBox.show()
    }

    // --- Watching the clipboard (unchanged from step 3) ---

    @objc func checkClipboard() {
        if pasteboard.changeCount == lastChangeCount { return }
        lastChangeCount = pasteboard.changeCount

        let types = pasteboard.types ?? []

        // Skip passwords and other items apps mark as secret.
        let secretType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        if types.contains(secretType) { return }

        // Text only: skip images and copied files. (Copying a file in Finder
        // also puts its name on the clipboard as text, so we check for that.)
        if types.contains(.fileURL) || types.contains(.png) || types.contains(.tiff) { return }

        guard let text = pasteboard.string(forType: .string) else { return }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }

        addToHistory(text)
    }

    func addToHistory(_ text: String) {
        history.removeAll { $0 == text }
        history.insert(text, at: 0)
        if history.count > maxHistory {
            history.removeLast()
        }
        rebuildMenu()
        saveHistory()
    }

    // Put text back on the clipboard. Used by both the menu and the search box.
    func copyToClipboard(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    // --- Saving and loading (unchanged from step 3) ---

    func loadHistory() {
        do {
            let data = try Data(contentsOf: historyFile)
            history = try JSONDecoder().decode([String].self, from: data)
            history = Array(history.prefix(maxHistory))
            print("📂 Loaded \(history.count) saved items")
        } catch {
            print("📂 No saved history yet, starting fresh")
        }
    }

    func saveHistory() {
        do {
            let data = try JSONEncoder().encode(history)
            try data.write(to: historyFile, options: .atomic)
        } catch {
            print("⚠️ Couldn't save history: \(error)")
        }
    }

    // --- The menu bar menu ---

    func rebuildMenu() {
        let menu = NSMenu()

        // New: a menu item for the search box, showing its shortcut.
        let search = NSMenuItem(title: "Search…", action: #selector(showSearch), keyEquivalent: "v")
        search.keyEquivalentModifierMask = [.command, .shift]
        search.target = self
        menu.addItem(search)
        menu.addItem(NSMenuItem.separator())

        if history.isEmpty {
            let empty = NSMenuItem(title: "Nothing copied yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }

        for (index, text) in history.enumerated() {
            let item = NSMenuItem(title: preview(of: text),
                                  action: #selector(copyItem(_:)),
                                  keyEquivalent: "")
            item.target = self
            item.tag = index
            item.toolTip = text
            menu.addItem(item)
        }

        menu.addItem(NSMenuItem.separator())

        let clear = NSMenuItem(title: "Clear History", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = !history.isEmpty
        menu.addItem(clear)

        // A ✓ appears next to this when the app is set to start at login.
        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleOpenAtLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        let quit = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
    }

    @objc func copyItem(_ sender: NSMenuItem) {
        copyToClipboard(history[sender.tag])
    }

    @objc func clearHistory() {
        history.removeAll()
        rebuildMenu()
        saveHistory()
    }

    // Turn "start when I log in" on or off. macOS shows this app under
    // System Settings → General → Login Items, and you can change it there too.
    @objc func toggleOpenAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            // This fails if you run the bare program instead of the .app.
            let alert = NSAlert()
            alert.messageText = "Couldn't change Open at Login"
            alert.informativeText = "Make sure you're running Clipboard Manager.app (built with build.sh).\n\n\(error.localizedDescription)"
            alert.runModal()
        }
        rebuildMenu()  // refresh the ✓
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }
}

// MARK: - The ⌘⇧V search box

// A normal panel refuses keyboard focus when it has no title bar.
// This tiny subclass says "yes, you can type in me".
class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

class SearchBox: NSObject, NSSearchFieldDelegate, NSTableViewDataSource,
                 NSTableViewDelegate, NSWindowDelegate {
    weak var app: ClipboardApp?
    var results: [String] = []   // the history items matching what you typed

    let width: CGFloat = 520
    let height: CGFloat = 380
    let panel: KeyablePanel
    let searchField = NSSearchField()
    let tableView = NSTableView()

    override init() {
        // ".nonactivatingPanel" lets the box take your typing WITHOUT pulling
        // you out of the app you were in. So when it closes, you're right
        // back where you were and ⌘V pastes there.
        panel = KeyablePanel(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                             styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: true)
        super.init()

        panel.level = .floating          // stay above other windows
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self

        // Frosted-glass background with rounded corners.
        let background = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        background.material = .popover
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 12
        background.layer?.masksToBounds = true
        panel.contentView = background

        // The search box at the top. (Mac coordinates start at the BOTTOM-left.)
        searchField.frame = NSRect(x: 12, y: height - 12 - 30, width: width - 24, height: 30)
        searchField.font = .systemFont(ofSize: 16)
        searchField.placeholderString = "Search clipboard history…"
        searchField.delegate = self
        background.addSubview(searchField)

        // The list of results underneath, inside a scroll view.
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("text"))
        column.width = width - 30
        tableView.addTableColumn(column)
        tableView.headerView = nil       // no column title
        tableView.rowHeight = 26
        tableView.backgroundColor = .clear
        tableView.style = .fullWidth
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(rowClicked)  // single click = choose

        let scrollView = NSScrollView(frame: NSRect(x: 6, y: 8, width: width - 12,
                                                    height: height - 12 - 30 - 8 - 8))
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        background.addSubview(scrollView)
    }

    func show() {
        searchField.stringValue = ""
        updateResults()
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(searchField)  // so you can type straight away
    }

    func close() {
        panel.orderOut(nil)
    }

    // Filter the history by whatever is in the search box.
    func updateResults() {
        let query = searchField.stringValue
        let history = app?.history ?? []
        results = query.isEmpty
            ? history
            : history.filter { $0.localizedCaseInsensitiveContains(query) }
        tableView.reloadData()
        if !results.isEmpty {
            selectRow(0)
        }
    }

    func selectRow(_ row: Int) {
        tableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        tableView.scrollRowToVisible(row)
    }

    func choose(row: Int) {
        guard row >= 0 && row < results.count else { return }
        app?.copyToClipboard(results[row])
        close()
    }

    @objc func rowClicked() {
        choose(row: tableView.clickedRow)
    }

    // --- Delegate methods: macOS calls these for us ---

    // Called every time the text in the search box changes.
    func controlTextDidChange(_ obj: Notification) {
        updateResults()
    }

    // Called for special keys pressed while typing in the search box.
    // Returning true means "I handled it".
    func control(_ control: NSControl, textView: NSTextView,
                 doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveUp(_:)):           // ↑
            selectRow(max(tableView.selectedRow - 1, 0))
            return !results.isEmpty
        case #selector(NSResponder.moveDown(_:)):         // ↓
            selectRow(min(tableView.selectedRow + 1, results.count - 1))
            return !results.isEmpty
        case #selector(NSResponder.insertNewline(_:)):    // Return
            choose(row: tableView.selectedRow)
            return true
        case #selector(NSResponder.cancelOperation(_:)):  // Esc
            close()
            return true
        default:
            return false
        }
    }

    // How many rows the list has.
    func numberOfRows(in tableView: NSTableView) -> Int {
        results.count
    }

    // What to show in each row.
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?,
                   row: Int) -> NSView? {
        let label = NSTextField(labelWithString: preview(of: results[row], maxLength: 80))
        label.font = .systemFont(ofSize: 14)
        label.lineBreakMode = .byTruncatingTail
        label.toolTip = results[row]
        label.translatesAutoresizingMaskIntoConstraints = false

        let cell = NSTableCellView()
        cell.addSubview(label)
        cell.textField = label
        // Keep the text vertically centred with a little padding on the sides.
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    // Close the box if you click somewhere else.
    func windowDidResignKey(_ notification: Notification) {
        close()
    }
}

// MARK: - Start the app

let app = NSApplication.shared
let delegate = ClipboardApp()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
