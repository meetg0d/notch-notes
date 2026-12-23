import AppKit
import Testing
@testable import NotchNotes

/// Swift Testing waits on a bare run loop, and the first window event would end it and the tests with it.
/// This hands the main thread to AppKit instead, as in the real app.
let appKit: Void = {
    NSApplication.shared.setActivationPolicy(.accessory)
    CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue) {
        MainActor.assumeIsolated { NSApp.run() }
    }
}()

/// Someone may be typing in another app while the tests run, so they leave the keyboard alone unless told otherwise.
nonisolated let mayTakeKeyboard = ProcessInfo.processInfo.environment["NOTCH_NOTES_KEYBOARD_TESTS"] != nil

/// Drives the real windows with a pretend pointer, so the one on the desk stays where it is.
@Suite(.serialized) struct NotchControllerTests {
    private final class Pointer {
        var location = CGPoint(x: -1000, y: -1000)
    }

    private let pointer = Pointer()
    private let folder = TemporaryFolder()
    private let store: NotesStore
    private let controller: NotchController
    private var notch: CGRect { controller.state.notch.frame }

    init() {
        _ = appKit
        store = NotesStore(directory: folder.url)
        controller = NotchController(store: store) { [pointer] in pointer.location }
        controller.panel.acceptsKeyboard = mayTakeKeyboard
    }

    /// Waits until something is true, or gives up.
    @discardableResult
    private func wait(for limit: Duration = .seconds(3), until condition: () -> Bool = { false }) async -> Bool {
        let end = ContinuousClock.now + limit
        while ContinuousClock.now < end {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    private func hover() {
        pointer.location = CGPoint(x: notch.midX, y: notch.maxY)
        controller.hoverView.onEnter()
    }

    private func click(x: CGFloat, fromTop y: CGFloat) {
        let window = controller.panel
        func event(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(
                with: type,
                location: CGPoint(x: x, y: window.frame.height - y),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            )!
        }
        NSApp.postEvent(event(.leftMouseUp), atStart: false)
        NSApp.sendEvent(event(.leftMouseDown))
    }

    /// Handed to the window directly, so nothing is typed anywhere else.
    private func press(_ characters: String, code: UInt16) {
        let window = controller.panel
        window.sendEvent(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: code
        )!)
    }

    private func first<V: NSView>(_ type: V.Type, in view: NSView) -> V? {
        for subview in view.subviews {
            if let match = subview as? V ?? first(type, in: subview) { return match }
        }
        return nil
    }

    private func finish() {
        controller.panel.orderOut(nil)
        controller.hoverWindow.orderOut(nil)
        // A save that is still waiting would bring the temporary folder back.
        store.saveNow()
    }

    @Test func theNotchCatchesThePointer() async {
        defer { finish() }
        await wait(for: .milliseconds(200))
        for point in [CGPoint(x: notch.midX, y: notch.midY), CGPoint(x: notch.minX + 2, y: notch.maxY - 1)] {
            #expect(NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0) == controller.hoverWindow.windowNumber)
        }
    }

    @Test func hoveringOpensAndLeavingCloses() async {
        defer { finish() }
        hover()
        #expect(await wait { controller.state.isOpen })
        #expect(controller.panel.isVisible)
        #expect(!controller.panel.isKeyWindow, "Looking at notes must not take the keyboard")

        await wait(for: .milliseconds(600))
        #expect(controller.state.isOpen, "It stays while the pointer is on it")

        pointer.location = CGPoint(x: notch.midX, y: notch.minY - 500)
        #expect(await wait { !controller.state.isOpen })
        #expect(await wait { !controller.panel.isVisible }, "A closed panel must not cover the menu bar")
    }

    @Test func passingThroughDoesNotOpen() async {
        defer { finish() }
        hover()
        await wait(for: .milliseconds(30))
        controller.hoverView.onExit()
        await wait(for: .milliseconds(300))
        #expect(!controller.state.isOpen)
    }

    @Test func oneClickStartsWritingAndEscCloses() async {
        defer { finish() }
        hover()
        #expect(await wait { controller.state.isOpen })
        await wait(for: .milliseconds(600))

        // Near the bottom of the card, well below its text.
        click(x: controller.panel.frame.width / 2, fromTop: notch.height + 150)
        #expect(await wait { controller.panel.firstResponder is NSTextView })
        press("!", code: 18)
        #expect(store.notes[0].text.hasSuffix("done.!"))

        press("\u{1b}", code: 53)
        #expect(!controller.state.isOpen)
        #expect(await wait { !controller.panel.isVisible })
    }

    @Test(.enabled(if: mayTakeKeyboard)) func staysOpenWhileSomeoneIsTyping() async {
        defer { finish() }
        hover()
        #expect(await wait { controller.state.isOpen })
        controller.addNote()
        #expect(await wait { controller.panel.isEditingText })

        pointer.location = CGPoint(x: 10, y: 10)
        await wait(for: .milliseconds(800))
        #expect(controller.state.isOpen)
    }

    @Test func swipingSidewaysOverANoteScrollsTheRow() async throws {
        defer { finish() }
        for text in ["B", "C", "D", "E"] { store.setText(text, for: store.add().id) }
        hover()
        #expect(await wait { controller.state.isOpen })
        await wait(for: .milliseconds(600))

        // The outermost scroll view is the row. The ones inside it hold the text of each note.
        let content = try #require(controller.panel.contentView)
        let row = try #require(first(NSScrollView.self, in: content))
        let note = try #require(first(NSTextView.self, in: row))
        let start = row.contentView.bounds.minX
        for (phase, distance) in [(1, -30), (2, -60), (2, -60), (4, 0)] {
            let event = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: 0, wheel2: Int32(distance), wheel3: 0))
            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            event.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase))
            note.scrollWheel(with: try #require(NSEvent(cgEvent: event)))
        }
        #expect(await wait { row.contentView.bounds.minX > start + 50 })
    }

    @Test func aNewNoteIsReadyToWriteIn() async {
        defer { finish() }
        hover()
        #expect(await wait { controller.state.isOpen })
        controller.addNote()
        #expect(store.notes.count == 2)
        // The caret has to land in the blank note, not in the one that was already there.
        #expect(await wait { (controller.panel.firstResponder as? NSTextView)?.string == "" })

        press("a", code: 0)
        #expect(store.notes.map(\.text).first == "a")
    }

    @Test func deletingDoesNotStrandThePointer() async {
        defer { finish() }
        for text in ["B", "C"] { store.setText(text, for: store.add().id) }
        hover()
        #expect(await wait { controller.state.isOpen })

        // Over the last of three cards, which is outside the panel once two are left.
        let width = Layout.openSize(noteCount: 3, notchHeight: notch.height).width
        pointer.location = CGPoint(x: notch.midX + width / 2 - 20, y: notch.minY - 180)
        await wait(for: .milliseconds(200))
        store.delete(store.notes[2].id)
        await wait(for: .milliseconds(900))
        #expect(controller.state.isOpen)

        pointer.location = CGPoint(x: 10, y: 10)
        #expect(await wait { !controller.state.isOpen })
    }
}
