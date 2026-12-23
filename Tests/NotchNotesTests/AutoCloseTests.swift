import Testing
@testable import NotchNotes

@Suite struct AutoCloseTests {
    private enum Moment { case inside, outside, inUse }

    /// Plays a timeline of milliseconds and says at which of them the panel would close.
    private func closings(heldUntil hold: Int = 0, _ timeline: KeyValuePairs<Int, Moment>) -> [Int] {
        let start = ContinuousClock.now
        var autoClose = AutoClose(heldUntil: start + .milliseconds(hold))
        return timeline.compactMap { time, moment in
            let closes = autoClose.shouldClose(
                pointerInside: moment == .inside,
                pinned: moment == .inUse,
                now: start + .milliseconds(time)
            )
            return closes ? time : nil
        }
    }

    @Test func closesOnceThePointerHasBeenAwayForAWhile() {
        #expect(closings([0: .inside, 100: .outside, 400: .outside, 450: .outside]) == [450])
    }

    @Test func aPointerThatComesBackStartsTheWaitAgain() {
        #expect(closings([0: .outside, 300: .inside, 400: .outside, 700: .outside, 750: .outside]) == [750])
    }

    @Test func staysOpenWhileInUse() {
        #expect(closings([0: .inUse, 60_000: .inUse, 60_050: .outside, 60_400: .outside]) == [60_400])
    }

    @Test func aHoldLastsUntilTimeRunsOut() {
        #expect(closings(heldUntil: 5000, [0: .outside, 4900: .outside, 5000: .outside, 5350: .outside]) == [5350])
    }

    @Test func aHoldEndsAsSoonAsThePointerArrives() {
        #expect(closings(heldUntil: 5000, [0: .outside, 1000: .inside, 1100: .outside, 1450: .outside]) == [1450])
    }
}
