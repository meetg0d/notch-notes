/// Decides when the open panel should tuck itself away.
nonisolated struct AutoClose {
    /// How long the pointer may stray outside before the panel closes.
    static let delay: Duration = .milliseconds(350)

    private var heldUntil: ContinuousClock.Instant?
    private var outsideSince: ContinuousClock.Instant?

    /// `heldUntil` keeps the panel up when it opened without the pointer, until the pointer arrives or time runs out.
    init(heldUntil: ContinuousClock.Instant? = nil) {
        self.heldUntil = heldUntil
    }

    mutating func shouldClose(pointerInside: Bool, pinned: Bool, now: ContinuousClock.Instant) -> Bool {
        if pointerInside { heldUntil = nil }
        if pointerInside || pinned {
            outsideSince = nil
            return false
        }
        if let heldUntil, now < heldUntil { return false }

        let since = outsideSince ?? now
        outsideSince = since
        return now - since >= Self.delay
    }
}
