import Testing
@testable import SidePaneKit

@Suite struct DisplayChangeTrackerTests {
    private let landscape = ClientDisplay(pixelWidth: 2732, pixelHeight: 2048, scale: 2)
    private let portrait = ClientDisplay(pixelWidth: 2048, pixelHeight: 2732, scale: 2)
    private let start = ContinuousClock.Instant.now

    @Test func wishBeforeResetWaitsForHelloAck() {
        var tracker = DisplayChangeTracker()
        #expect(tracker.want(portrait, now: start) == nil)
        #expect(tracker.reset(current: landscape, now: start) == DisplayChangeRequest(sequence: 1, display: portrait))
    }

    @Test func resetWithSameDisplayIssuesNothing() {
        var tracker = DisplayChangeTracker()
        _ = tracker.want(portrait, now: start)
        #expect(tracker.reset(current: portrait, now: start) == nil)
        #expect(tracker.pending == nil)
    }

    @Test func wantingCurrentDisplayIssuesNothing() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        #expect(tracker.want(landscape, now: start) == nil)
    }

    @Test func onlyOneRequestAtATime() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        #expect(tracker.want(portrait, now: start) == DisplayChangeRequest(sequence: 1, display: portrait))
        #expect(tracker.want(landscape, now: start) == nil)
        #expect(tracker.want(portrait, now: start) == nil)
        #expect(tracker.pending?.sequence == 1)
    }

    @Test func matchingResponseIsApplied() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        _ = tracker.want(portrait, now: start)
        #expect(tracker.received(sequence: 1, width: 2048, height: 2732, now: start) == .applied(portrait, next: nil))
        #expect(tracker.current == portrait)
        #expect(tracker.pending == nil)
    }

    @Test func staleSequenceIsIgnored() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        #expect(tracker.received(sequence: 1, width: 2048, height: 2732, now: start) == .stale)
        _ = tracker.want(portrait, now: start)
        #expect(tracker.received(sequence: 7, width: 2048, height: 2732, now: start) == .stale)
        #expect(tracker.pending?.sequence == 1)
        #expect(tracker.current == landscape)
    }

    @Test func differentSizeIsRefusedWithoutRetry() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        _ = tracker.want(portrait, now: start)
        #expect(tracker.received(sequence: 1, width: 2732, height: 2048, now: start) == .refused(landscape, next: nil))
        #expect(tracker.current == landscape)
        #expect(tracker.pending == nil)
        #expect(tracker.want(landscape, now: start) == nil)
        #expect(tracker.want(portrait, now: start) == DisplayChangeRequest(sequence: 2, display: portrait))
    }

    @Test func wishChangedDuringWaitIssuesNextRequest() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        _ = tracker.want(portrait, now: start)
        _ = tracker.want(landscape, now: start)
        #expect(tracker.received(sequence: 1, width: 2048, height: 2732, now: start)
            == .applied(portrait, next: DisplayChangeRequest(sequence: 2, display: landscape)))
        #expect(tracker.pending?.sequence == 2)
    }

    @Test func wishThatReturnsToRequestedIssuesNothing() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        _ = tracker.want(portrait, now: start)
        _ = tracker.want(landscape, now: start)
        _ = tracker.want(portrait, now: start)
        #expect(tracker.received(sequence: 1, width: 2048, height: 2732, now: start) == .applied(portrait, next: nil))
    }

    @Test func overdueAfterTimeout() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        #expect(!tracker.isOverdue(now: start + .seconds(10)))
        _ = tracker.want(portrait, now: start)
        #expect(!tracker.isOverdue(now: start + .milliseconds(4_999)))
        #expect(tracker.isOverdue(now: start + .seconds(5)))
        _ = tracker.received(sequence: 1, width: 2048, height: 2732, now: start + .seconds(1))
        #expect(!tracker.isOverdue(now: start + .seconds(10)))
    }

    @Test func resetClearsPendingAndRestartsSequence() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        _ = tracker.want(portrait, now: start)
        #expect(tracker.reset(current: portrait, now: start) == nil)
        #expect(tracker.pending == nil)
        #expect(!tracker.isOverdue(now: start + .seconds(10)))
        #expect(tracker.want(landscape, now: start) == DisplayChangeRequest(sequence: 1, display: landscape))
    }

    @Test func sequenceWrapsAround() {
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: landscape, now: start)
        var expected: UInt16 = 1
        var target = portrait
        for _ in 0..<70_000 {
            let request = tracker.want(target, now: start)
            #expect(request?.sequence == expected)
            _ = tracker.received(sequence: expected, width: target.pixelWidth, height: target.pixelHeight, now: start)
            expected &+= 1
            target = target == portrait ? landscape : portrait
        }
    }

    @Test func phoneScaleChangeIsAppliedByStreamSize() {
        let phoneDefault = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
        let phoneMoreSpace = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 2)
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: phoneMoreSpace, now: start)
        #expect(tracker.want(phoneDefault, now: start) == DisplayChangeRequest(sequence: 1, display: phoneDefault))
        #expect(tracker.received(sequence: 1, width: 1912, height: 880, now: start) == .applied(phoneDefault, next: nil))
        #expect(tracker.current == phoneDefault)
    }

    @Test func phoneScaleChangeRefusedKeepsPreviousDisplay() {
        let phoneDefault = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
        let phoneMoreSpace = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 2)
        var tracker = DisplayChangeTracker()
        _ = tracker.reset(current: phoneDefault, now: start)
        _ = tracker.want(phoneMoreSpace, now: start)
        #expect(tracker.received(sequence: 1, width: 1912, height: 880, now: start) == .refused(phoneDefault, next: nil))
        #expect(tracker.current == phoneDefault)
    }
}
