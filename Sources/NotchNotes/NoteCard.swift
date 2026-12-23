import SwiftUI

/// One sticky note. Its controls stay hidden until the pointer or the caret is on it.
struct NoteCard: View {
    let note: Note
    let width: CGFloat
    let store: NotesStore
    let state: PanelState

    @State private var isHovered = false
    @State private var isFocused = false

    /// Long notes fade out within this margin, so resting text is never touched by it.
    private static let margin = CGSize(width: 14, height: 12)
    /// Controls are easier to hit than they look.
    private static let target = CGSize(width: 24, height: 34)
    private static let swatch: CGFloat = 14

    var body: some View {
        VStack(spacing: 0) {
            editor
            toolbar
        }
        .frame(width: width, height: Layout.card.height)
        .background(note.color.paper, in: .rect(cornerRadius: Layout.cardRadius, style: .continuous))
        .onHover { isHovered = $0 }
        // Paper is light even though the panel is dark. This keeps selected text readable.
        .environment(\.colorScheme, .light)
    }

    private var editor: some View {
        NoteEditor(
            text: note.text,
            ink: NSColor(note.color.ink),
            margin: Self.margin,
            wantsKeyboard: state.noteToEdit == note.id,
            onChange: { store.setText($0, for: note.id) },
            onFocusChange: { isFocused = $0 },
            onKeyboardTaken: { state.noteToEdit = nil }
        )
        .overlay(alignment: .topLeading) {
            if note.text.isEmpty {
                Text("Write something")
                    .font(Font(NoteEditor.font))
                    .foregroundStyle(note.color.ink.opacity(0.7))
                    .padding(.leading, Self.margin.width)
                    .padding(.top, Self.margin.height)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .mask { EdgeFade(axis: .vertical, start: Self.margin.height, end: Self.margin.height) }
    }

    private var toolbar: some View {
        let isActive = isHovered || isFocused
        return HStack(spacing: 0) {
            ForEach(NoteColor.allCases, id: \.self) { color in
                Button {
                    withAnimation(Motion.quick) { store.setColor(color, for: note.id) }
                } label: {
                    Circle()
                        .fill(color.paper)
                        .strokeBorder(
                            note.color.ink.opacity(color == note.color ? 0.85 : 0.3),
                            lineWidth: color == note.color ? 2 : 1
                        )
                        .frame(width: Self.swatch, height: Self.swatch)
                        .frame(width: Self.target.width, height: Self.target.height)
                        .contentShape(.rect)
                }
                .help(color.name)
                .accessibilityLabel(color.name)
                .accessibilityAddTraits(color == note.color ? .isSelected : [])
            }
            Spacer(minLength: 0)
            // A blank note goes away by itself.
            if !note.isBlank {
                Button {
                    withAnimation(Motion.rearrange) { store.delete(note.id) }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(note.color.ink)
                        .frame(width: Self.target.width, height: Self.target.height)
                        .contentShape(.rect)
                }
                .help("Delete")
                .accessibilityLabel("Delete note")
            }
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, Self.margin.width - (Self.target.width - Self.swatch) / 2)
        .opacity(isActive ? 1 : 0)
        .animation(Motion.quick, value: isActive)
    }
}

private struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.55 : 1)
    }
}

extension NoteColor {
    var name: String { rawValue.capitalized }

    /// Equal lightness in every hue, so no color shouts over the others.
    var paper: Color {
        switch self {
        case .yellow: Color(hex: 0xFADD72)
        case .pink: Color(hex: 0xFEB7C7)
        case .blue: Color(hex: 0xA3D9FD)
        case .green: Color(hex: 0xB5E8A9)
        }
    }

    /// A very dark tint of the paper. At least 8.5:1 against it.
    var ink: Color {
        switch self {
        case .yellow: Color(hex: 0x372D07)
        case .pink: Color(hex: 0x44212B)
        case .blue: Color(hex: 0x0D3146)
        case .green: Color(hex: 0x1E3419)
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
