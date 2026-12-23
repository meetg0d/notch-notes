import AppKit
import SwiftUI

/// A borderless window that floats over the menu bar on every Space without activating the app.
final class OverlayPanel: NSPanel {
    var onCancel: () -> Void = {}
    var acceptsKeyboard: Bool

    init(levelAboveMenuBar offset: Int, acceptsKeyboard: Bool) {
        self.acceptsKeyboard = acceptsKeyboard
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + offset)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        canHide = false
        animationBehavior = .none
        // Looking at notes must not steal the keyboard. Only clicking into one does.
        becomesKeyOnlyIfNeeded = true
        allowsToolTipsWhenApplicationIsInactive = true
    }

    override var canBecomeKey: Bool { acceptsKeyboard }
    override var canBecomeMain: Bool { false }

    /// AppKit would otherwise push the window down below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func cancelOperation(_ sender: Any?) { onCancel() }

    /// True while someone is typing in a note.
    var isEditingText: Bool { isKeyWindow && firstResponder is NSTextView }
}

/// Sits exactly over the notch and reports the pointer. Costs nothing while the pointer is elsewhere.
final class HoverView: NSView {
    var onEnter: () -> Void = {}
    var onExit: () -> Void = {}
    var onClick: () -> Void = {}
    /// Displays without a notch get a small black tab, so there is something to aim for.
    var drawsTab = false { didSet { needsDisplay = true } }

    override var isFlipped: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        ))
    }

    override func mouseEntered(with event: NSEvent) { onEnter() }
    override func mouseExited(with event: NSEvent) { onExit() }
    override func mouseDown(with event: NSEvent) { onClick() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard drawsTab else { return }
        NSColor.black.setFill()
        NSBezierPath(cgPath: NotchShape(ear: 0, corner: NotchShape.closedCorner).path(in: bounds).cgPath).fill()
    }
}

/// Lets the first click land on a control even though the app is never active.
final class PanelHostingView: NSHostingView<PanelView> {
    required init(rootView: PanelView) {
        super.init(rootView: rootView)
        sizingOptions = []
        safeAreaRegions = []
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
