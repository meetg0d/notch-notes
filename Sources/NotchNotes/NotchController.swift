import AppKit
import Observation
import SwiftUI

/// What the views need to know about the window they live in.
@Observable
final class PanelState {
    fileprivate(set) var isOpen = false
    fileprivate(set) var notch = Notch(frame: .zero, isPhysical: false)
    /// A note that should take the keyboard as soon as its card is on screen.
    var noteToEdit: Note.ID?
}

/// Opens the panel when the pointer reaches the notch and closes it when the pointer leaves.
final class NotchController: NSObject {
    /// Long enough to ignore a pointer that is only passing through.
    static let hoverDelay: Duration = .milliseconds(90)
    /// How far outside the panel the pointer still counts as inside.
    static let tolerance: CGFloat = 12

    let state = PanelState()
    let panel = OverlayPanel(levelAboveMenuBar: 1, acceptsKeyboard: true)
    let hoverWindow = OverlayPanel(levelAboveMenuBar: 2, acceptsKeyboard: false)
    let hoverView = HoverView()

    private let store: NotesStore
    private let pointerLocation: () -> CGPoint
    private var pendingOpen: Task<Void, Never>?
    private var pointerWatch: Task<Void, Never>?
    private var isMenuOpen = false
    private var reach = CGRect.null

    init(store: NotesStore, pointerLocation: @escaping () -> CGPoint = { NSEvent.mouseLocation }) {
        self.store = store
        self.pointerLocation = pointerLocation
        super.init()

        hoverView.onEnter = { [weak self] in self?.pointerEnteredNotch() }
        hoverView.onExit = { [weak self] in self?.pendingOpen?.cancel() }
        hoverView.onClick = { [weak self] in self?.open() }
        hoverWindow.contentView = hoverView
        // Said explicitly, a clear window still catches the pointer. Left alone, it lets everything through.
        hoverWindow.ignoresMouseEvents = false

        panel.onCancel = { [weak self] in self?.close() }
        panel.contentView = PanelHostingView(rootView: PanelView(
            store: store,
            state: state,
            addNote: { [weak self] in self?.addNote() }
        ))

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(placeWindows), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(menuDidOpen), name: NSMenu.didBeginTrackingNotification, object: nil)
        center.addObserver(self, selector: #selector(menuDidClose), name: NSMenu.didEndTrackingNotification, object: nil)
        placeWindows()
    }

    // MARK: Opening and closing

    /// `hold` keeps the panel up for a while when it opens without the pointer being there.
    func open(holdFor hold: Duration = .zero) {
        pendingOpen?.cancel()
        guard !state.isOpen, !state.notch.frame.isEmpty else { return }
        // Never an empty panel. There is always a note to write in.
        if store.notes.isEmpty { store.add() }
        panel.orderFrontRegardless()
        // Lay out the closed shape first, so there is something to grow from.
        panel.contentView?.layoutSubtreeIfNeeded()
        // AppKit focuses the first note by itself, which would show its controls uninvited.
        panel.makeFirstResponder(nil)
        withAnimation(Motion.open) { state.isOpen = true }
        watchPointer(holdFor: hold)
    }

    func close() {
        pendingOpen?.cancel()
        pointerWatch?.cancel()
        guard state.isOpen else { return }
        panel.makeFirstResponder(nil)
        withAnimation(Motion.close) {
            state.isOpen = false
        } completion: { [weak self] in
            self?.finishClosing()
        }
    }

    func addNote() {
        panel.makeKey()
        // In one step, so the new card already finds the request when it appears.
        withAnimation(Motion.rearrange) { state.noteToEdit = store.add().id }
    }

    private func finishClosing() {
        // The pointer may have come back while the panel was closing.
        guard !state.isOpen else { return }
        panel.orderOut(nil)
        store.discardBlankNotes()
    }

    // MARK: Pointer

    private func pointerEnteredNotch() {
        // A pressed button means something is being dragged past, not a request for notes.
        guard !state.isOpen, NSEvent.pressedMouseButtons == 0 else { return }
        pendingOpen?.cancel()
        pendingOpen = Task { [weak self] in
            try? await Task.sleep(for: Self.hoverDelay)
            guard !Task.isCancelled else { return }
            self?.open()
        }
    }

    /// Runs only while the panel is open.
    private func watchPointer(holdFor hold: Duration) {
        let clock = ContinuousClock()
        var autoClose = AutoClose(heldUntil: clock.now + hold)
        reach = .null
        pointerWatch?.cancel()
        pointerWatch = Task { [weak self] in
            while true {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, let self else { return }
                if autoClose.shouldClose(pointerInside: isPointerInside(), pinned: isInUse, now: clock.now) {
                    close()
                    return
                }
            }
        }
    }

    private func isPointerInside() -> Bool {
        let notch = state.notch.frame
        let size = Layout.openSize(noteCount: store.notes.count, notchHeight: notch.height)
        let area = CGRect(x: notch.midX - size.width / 2, y: notch.maxY - size.height, width: size.width, height: size.height)
            .insetBy(dx: -Self.tolerance, dy: -Self.tolerance)
        let pointer = pointerLocation()
        // Deleting a note shrinks the panel, which must not leave the pointer stranded outside it.
        reach = area.contains(pointer) ? area : reach.union(area)
        return reach.contains(pointer)
    }

    private var isInUse: Bool {
        panel.isEditingText || isMenuOpen || NSEvent.pressedMouseButtons != 0
    }

    // MARK: Notifications

    @objc private func placeWindows() {
        guard let notch = Notch.current() else {
            hoverWindow.orderOut(nil)
            return
        }
        state.notch = notch
        hoverView.drawsTab = !notch.isPhysical
        hoverWindow.setFrame(notch.frame, display: true)
        hoverWindow.orderFrontRegardless()

        let size = Layout.windowSize(notchHeight: notch.frame.height)
        let origin = CGPoint(x: notch.frame.midX - size.width / 2, y: notch.frame.maxY - size.height)
        panel.setFrame(CGRect(origin: origin, size: size), display: false)
    }

    @objc private func menuDidOpen() { isMenuOpen = true }
    @objc private func menuDidClose() { isMenuOpen = false }
}
