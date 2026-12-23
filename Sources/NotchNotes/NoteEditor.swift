import AppKit
import SwiftUI

/// The text of one note. SwiftUI's own editor can't keep its text clear of the fades at the top and bottom,
/// and shares one undo history between all notes.
struct NoteEditor: NSViewRepresentable {
    static let font: NSFont = {
        let size: CGFloat = 14
        let font = NSFont.systemFont(ofSize: size, weight: .medium)
        return font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
    }()

    let text: String
    let ink: NSColor
    let margin: CGSize
    /// True while this note is waiting to be written in.
    let wantsKeyboard: Bool
    let onChange: (String) -> Void
    let onFocusChange: (Bool) -> Void
    let onKeyboardTaken: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = NoteTextView(frame: .zero)
        textView.delegate = context.coordinator
        textView.appearance = NSAppearance(named: .aqua)
        textView.setAccessibilityLabel("Note")
        textView.drawsBackground = false
        textView.isRichText = false
        textView.allowsUndo = true
        // Notes hold commands and passwords, which curly quotes and long dashes would break.
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false

        textView.textContainerInset = margin
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.autoresizingMask = .width

        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        // Sideways swipes belong to the row of notes.
        scrollView.horizontalScrollElasticity = .none
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.editor = self
        guard let textView = scrollView.documentView as? NoteTextView else { return }
        textView.onFocusChange = onFocusChange

        if textView.insertionPointColor != ink || textView.string != text {
            let spacing = NSMutableParagraphStyle()
            spacing.lineSpacing = 2
            let style: [NSAttributedString.Key: Any] = [.font: Self.font, .foregroundColor: ink, .paragraphStyle: spacing]
            textView.typingAttributes = style
            textView.insertionPointColor = ink
            textView.selectedTextAttributes = [.backgroundColor: ink.withAlphaComponent(0.18)]
            if textView.string != text { textView.string = text }
            textView.textStorage?.setAttributes(style, range: NSRange(location: 0, length: textView.string.utf16.count))
        }

        if wantsKeyboard {
            // Once this update is over, the view is in its window and can take the keyboard.
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
                onKeyboardTaken()
            }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var editor: NoteEditor
        private let undoManager = UndoManager()

        init(_ editor: NoteEditor) { self.editor = editor }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            editor.onChange(textView.string)
        }

        func undoManager(for view: NSTextView) -> UndoManager? { undoManager }
    }
}

private final class NoteTextView: NSTextView {
    var onFocusChange: (Bool) -> Void = { _ in }

    /// One click is enough to start writing, even though the app is never the active one.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { report(true) }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted { report(false) }
        return accepted
    }

    /// Deferred, because losing focus can happen while SwiftUI is in the middle of removing the note.
    private func report(_ isFocused: Bool) {
        DispatchQueue.main.async { [onFocusChange] in onFocusChange(isFocused) }
    }
}
