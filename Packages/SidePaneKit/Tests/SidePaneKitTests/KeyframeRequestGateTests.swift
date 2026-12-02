import Testing
@testable import SidePaneKit

struct KeyframeRequestGateTests {
    private let lossInterval: UInt64 = 250_000_000
    private let ms: UInt64 = 1_000_000

    private func request(_ gate: inout KeyframeRequestGate, at now: UInt64, interval: UInt64) -> Bool {
        gate.shouldRequest(now: now, minimumInterval: interval)
    }

    @Test func firstRequestPasses() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: lossInterval) == true)
    }

    @Test func waitsForPendingKeyframeBeyondMinimumInterval() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: lossInterval) == true)
        #expect(request(&gate, at: 300 * ms, interval: lossInterval) == false)
        #expect(request(&gate, at: 499 * ms, interval: lossInterval) == false)
    }

    @Test func retriesWhenPendingKeyframeTimesOut() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: lossInterval) == true)
        #expect(request(&gate, at: 500 * ms, interval: lossInterval) == true)
    }

    @Test func arrivedKeyframeFallsBackToMinimumInterval() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: lossInterval) == true)
        gate.keyframeReceived()
        #expect(request(&gate, at: 200 * ms, interval: lossInterval) == false)
        #expect(request(&gate, at: 250 * ms, interval: lossInterval) == true)
    }

    @Test func pendingKeyframeRetriesAtTimeoutEvenForSlowerReasons() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: lossInterval) == true)
        #expect(request(&gate, at: 499 * ms, interval: 1_000 * ms) == false)
        #expect(request(&gate, at: 500 * ms, interval: 1_000 * ms) == true)
    }

    @Test func slowerReasonAppliesWhenNothingIsPending() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: 1_000 * ms) == true)
        gate.keyframeReceived()
        #expect(request(&gate, at: 600 * ms, interval: 1_000 * ms) == false)
        #expect(request(&gate, at: 1_000 * ms, interval: 1_000 * ms) == true)
    }

    @Test func rejectedRequestDoesNotRestartTheWait() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 0, interval: lossInterval) == true)
        #expect(request(&gate, at: 400 * ms, interval: lossInterval) == false)
        #expect(request(&gate, at: 500 * ms, interval: lossInterval) == true)
    }

    @Test func clockGoingBackwardsDoesNotTrap() {
        var gate = KeyframeRequestGate()
        #expect(request(&gate, at: 1_000 * ms, interval: lossInterval) == true)
        #expect(request(&gate, at: 0, interval: lossInterval) == false)
    }
}
