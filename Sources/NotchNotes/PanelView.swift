import SwiftUI

/// One set of timings, so everything in the panel moves alike.
enum Motion {
    static let open = Animation.spring(duration: 0.38, bounce: 0.15)
    static let close = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.26)
    /// The panel leads and the notes follow, so they are never seen cut off by an edge that is still moving.
    static let reveal = Animation.easeOut(duration: 0.2).delay(0.12)
    static let conceal = Animation.easeOut(duration: 0.08)
    static let rearrange = Animation.spring(duration: 0.3, bounce: 0)
    static let quick = Animation.easeOut(duration: 0.12)
}

/// The notch, grown large enough to hold notes.
struct PanelView: View {
    let store: NotesStore
    let state: PanelState
    let addNote: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opensAtLogin = LoginItem.isEnabled

    var body: some View {
        let notch = state.notch.frame.size
        let open = Layout.openSize(noteCount: store.notes.count, notchHeight: notch.height)
        // With reduced motion the panel fades in at full size instead of growing.
        let isGrown = state.isOpen || reduceMotion
        let size = isGrown ? open : notch
        let outline = NotchShape(
            ear: isGrown ? Layout.ear : 0,
            corner: isGrown ? Layout.panelRadius : NotchShape.closedCorner
        )

        VStack(spacing: Layout.headerGap) {
            header.frame(height: notch.height)
            notes
        }
        .frame(width: open.width, height: open.height, alignment: .top)
        .scaleEffect(isGrown ? 1 : 0.95, anchor: .top)
        .animation(state.isOpen ? Motion.reveal : Motion.conceal) { $0.opacity(state.isOpen ? 1 : 0) }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipShape(outline)
        .background {
            outline
                .fill(.black)
                .shadow(color: .black.opacity(state.isOpen ? 0.35 : 0), radius: 16, y: 6)
        }
        .opacity(state.isOpen || !reduceMotion ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .onChange(of: state.isOpen) { _, isOpen in
            // It can also be changed in System Settings.
            if !isOpen { opensAtLogin = LoginItem.isEnabled }
        }
    }

    // MARK: Header

    /// The strip on either side of the camera. New notes appear right below the plus.
    private var header: some View {
        HStack(spacing: 4) {
            Button("New note", systemImage: "plus", action: addNote)
                .labelStyle(.iconOnly)
                .help("New note")

            Spacer(minLength: state.notch.frame.width)

            if let saveError = store.saveError {
                Button("Not saved", systemImage: "exclamationmark.triangle.fill", action: store.saveNow)
                    .labelStyle(.iconOnly)
                    .help("Not saved: \(saveError) Click to try again.")
            }
            if store.lastDeleted != nil {
                Button("Undo") { withAnimation(Motion.rearrange) { store.undoDelete() } }
                    .help("Bring back the deleted note")
                    .transition(.opacity)
            }
            menu
        }
        .buttonStyle(QuietButtonStyle())
        .padding(.horizontal, Layout.headerInset)
    }

    private var menu: some View {
        Menu("More", systemImage: "ellipsis") {
            Toggle("Open at Login", isOn: Binding {
                opensAtLogin
            } set: { enabled in
                LoginItem.setEnabled(enabled)
                opensAtLogin = LoginItem.isEnabled
            })
            .disabled(!LoginItem.isAvailable)
            Divider()
            Button("Quit Notch Notes") { NSApp.terminate(nil) }
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .menuIndicator(.hidden)
    }

    // MARK: Notes

    private var notes: some View {
        ScrollViewReader { scroller in
            ScrollView(.horizontal) {
                LazyHStack(spacing: Layout.gap) {
                    ForEach(store.notes) { note in
                        NoteCard(
                            note: note,
                            width: Layout.cardWidth(noteCount: store.notes.count),
                            store: store,
                            state: state
                        )
                        .transition(.scale(scale: 0.95, anchor: .top).combined(with: .opacity))
                    }
                }
            }
            .contentMargins(.horizontal, Layout.padding, for: .scrollContent)
            .scrollIndicators(.never)
            .scrollDisabled(store.notes.count <= Layout.visibleCards)
            .frame(height: Layout.card.height)
            // Cards dissolve into the panel at its sides instead of breaking its outline.
            .mask { EdgeFade(axis: .horizontal, start: Layout.padding, end: Layout.padding) }
            .onChange(of: state.noteToEdit) { _, id in
                guard let id else { return }
                withAnimation(Motion.rearrange) { scroller.scrollTo(id, anchor: .leading) }
            }
        }
    }
}

/// A mask that softens the two ends of something that scrolls.
struct EdgeFade: View {
    let axis: Axis
    let start: CGFloat
    let end: CGFloat

    var body: some View {
        let isRow = axis == .horizontal
        let layout = isRow ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        let from: UnitPoint = isRow ? .leading : .top
        let to: UnitPoint = isRow ? .trailing : .bottom
        layout {
            LinearGradient(colors: [.clear, .black], startPoint: from, endPoint: to)
                .frame(width: isRow ? start : nil, height: isRow ? nil : start)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: from, endPoint: to)
                .frame(width: isRow ? end : nil, height: isRow ? nil : end)
        }
    }
}

/// Nothing but the symbol until the pointer is over it.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        QuietButton(configuration: configuration)
    }

    private struct QuietButton: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(isHovered || configuration.isPressed ? 1 : 0.72))
                .padding(.horizontal, 7)
                .frame(minWidth: 26, minHeight: 24)
                .background(.white.opacity(configuration.isPressed ? 0.26 : isHovered ? 0.15 : 0), in: .capsule)
                .contentShape(.capsule)
                .onHover { isHovered = $0 }
                .animation(Motion.quick, value: isHovered)
        }
    }
}
