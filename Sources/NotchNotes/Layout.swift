import AppKit

/// The camera notch in screen coordinates, or a stand-in at the top center of a display without one.
nonisolated struct Notch: Equatable {
    var frame: CGRect
    var isPhysical: Bool

    @MainActor
    static func current() -> Notch? {
        for screen in NSScreen.screens {
            guard let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { continue }
            let size = CGSize(width: screen.frame.width - left.width - right.width, height: screen.safeAreaInsets.top)
            guard size.width > 0, size.height > 0 else { continue }
            let origin = CGPoint(x: screen.frame.minX + left.width, y: screen.frame.maxY - size.height)
            return Notch(frame: CGRect(origin: origin, size: size), isPhysical: true)
        }

        guard let screen = NSScreen.screens.first else { return nil }
        let size = CGSize(width: 160, height: max(24, screen.frame.maxY - screen.visibleFrame.maxY))
        let origin = CGPoint(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height)
        return Notch(frame: CGRect(origin: origin, size: size), isPhysical: false)
    }
}

nonisolated enum Layout {
    static let card = CGSize(width: 200, height: 204)
    static let cardRadius: CGFloat = 16
    static let gap: CGFloat = 10
    static let padding: CGFloat = 14
    static let headerGap: CGFloat = 6
    /// Lines the header symbols up with the text in the cards below.
    static let headerInset: CGFloat = 20
    /// Concentric with the cards inside.
    static let panelRadius = cardRadius + padding
    /// The outward curve where the panel meets the top of the screen.
    static let ear: CGFloat = 10
    static let shadow: CGFloat = 44
    static let visibleCards = 3
    /// How much of the next card shows when the row scrolls.
    static let peek: CGFloat = 26

    static func openSize(noteCount: Int, notchHeight: CGFloat) -> CGSize {
        let cards = CGFloat(min(max(noteCount, 2), visibleCards))
        let row = cards * card.width + (cards - 1) * gap
        return CGSize(
            width: row + 2 * padding + (noteCount > visibleCards ? peek : 0),
            height: notchHeight + headerGap + card.height + padding
        )
    }

    /// A lone note fills the smallest panel.
    static func cardWidth(noteCount: Int) -> CGFloat {
        noteCount > 1 ? card.width : 2 * card.width + gap
    }

    /// Room for the widest panel and its shadow. The window never resizes, so opening can't flicker.
    static func windowSize(notchHeight: CGFloat) -> CGSize {
        let open = openSize(noteCount: visibleCards + 1, notchHeight: notchHeight)
        return CGSize(width: open.width + 2 * (ear + shadow), height: open.height + shadow)
    }
}
