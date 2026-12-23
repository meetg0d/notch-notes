import AppKit

@main
enum NotchNotesApp {
    private static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: NotesStore?
    private var controller: NotchController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        quitOtherCopies()
        NSApp.mainMenu = makeMainMenu()

        let store = NotesStore()
        let controller = NotchController(store: store)
        self.store = store
        self.controller = controller

        if store.isFirstLaunch {
            store.saveNow()
            controller.open(holdFor: .seconds(8))
        }
    }

    /// Opening the app again while it runs shows the notes, since there is no Dock icon or window to find.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controller?.open(holdFor: .seconds(4))
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        store?.saveNow()
    }

    /// Two copies would overwrite each other's notes, so the newest one takes over.
    private func quitOtherCopies() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter { $0 != .current }
        others.forEach { $0.terminate() }

        // Let them finish saving before their file is read.
        let deadline = ContinuousClock.now + .seconds(2)
        while ContinuousClock.now < deadline, others.contains(where: { kill($0.processIdentifier, 0) == 0 }) {
            usleep(20_000)
        }
    }

    // MARK: Shortcuts

    /// Never on screen, but without it ⌘C, ⌘V and the rest do nothing in a note.
    private func makeMainMenu() -> NSMenu {
        let notes = NSMenu(title: "Notes")
        notes.addItem(withTitle: "New Note", action: #selector(newNote), keyEquivalent: "n").target = self
        notes.addItem(withTitle: "Close", action: #selector(closeNotes), keyEquivalent: "w").target = self

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let main = NSMenu()
        for submenu in [notes, edit] {
            let item = NSMenuItem()
            item.submenu = submenu
            main.addItem(item)
        }
        return main
    }

    @objc private func newNote() { controller?.addNote() }
    @objc private func closeNotes() { controller?.close() }
}
