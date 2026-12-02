import Testing
@testable import SidePaneKit

struct LinkClassifierTests {
    @Test(arguments: ["100.64.0.1", "100.100.5.9", "100.127.255.254", "mac-mini.tail1234.ts.net", "MAC.TS.NET", "fd7a:115c:a1e0::1", "fd7a:115c:a1e0:ab12::7%utun4"])
    func tailscaleHosts(host: String) {
        #expect(LinkClassifier.kind(forHost: host) == .tailscale)
    }

    @Test(arguments: ["192.168.1.20", "10.0.0.5", "100.63.255.255", "100.128.0.1", "101.64.0.1", "172.16.0.1", "fe80::1%en0", "mac-mini.local", "", "100.64.0", "100.64.0.1.2", "100.64.0.999"])
    func lanHosts(host: String) {
        #expect(LinkClassifier.kind(forHost: host) == .lan)
    }
}

struct LossHysteresisTests {
    private func feed(_ hysteresis: inout LossHysteresis, _ ratio: Double, times: Int = 1) {
        for _ in 0..<times {
            hysteresis.record(lossRatio: ratio)
        }
    }

    private let stableBeforeRecovery = ProfileConstants.recoverSampleCount - 1

    @Test func waitsForMinimumSampleBeforeDeciding() {
        var hysteresis = LossHysteresis()
        hysteresis.record(received: 14, lost: 1)
        #expect(!hysteresis.isDegraded)
        hysteresis.record(received: 30, lost: 0)
        #expect(!hysteresis.isDegraded)
        hysteresis.record(received: 14, lost: 1)
        #expect(hysteresis.isDegraded)
    }

    @Test func singleLostFrameInFullSampleStaysHealthy() {
        var hysteresis = LossHysteresis()
        hysteresis.record(received: 59, lost: 1)
        #expect(!hysteresis.isDegraded)
    }

    @Test func startsHealthy() {
        #expect(!LossHysteresis().isDegraded)
    }

    @Test func degradesAboveThreshold() {
        var hysteresis = LossHysteresis()
        feed(&hysteresis, 0.02)
        #expect(!hysteresis.isDegraded)
        feed(&hysteresis, 0.021)
        #expect(hysteresis.isDegraded)
    }

    @Test func recoversOnlyAfterStableSamples() {
        var hysteresis = LossHysteresis()
        feed(&hysteresis, 0.05)
        feed(&hysteresis, 0, times: stableBeforeRecovery)
        #expect(hysteresis.isDegraded)
        feed(&hysteresis, 0)
        #expect(!hysteresis.isDegraded)
    }

    @Test func middleLossResetsRecovery() {
        var hysteresis = LossHysteresis()
        feed(&hysteresis, 0.05)
        feed(&hysteresis, 0, times: stableBeforeRecovery)
        feed(&hysteresis, 0.01)
        feed(&hysteresis, 0, times: stableBeforeRecovery)
        #expect(hysteresis.isDegraded)
        feed(&hysteresis, 0)
        #expect(!hysteresis.isDegraded)
    }

    @Test func lossAboveThresholdDuringRecoveryRestartsCount() {
        var hysteresis = LossHysteresis()
        feed(&hysteresis, 0.05)
        feed(&hysteresis, 0)
        feed(&hysteresis, 0.03)
        feed(&hysteresis, 0, times: stableBeforeRecovery)
        #expect(hysteresis.isDegraded)
        feed(&hysteresis, 0)
        #expect(!hysteresis.isDegraded)
    }
}

struct LossCounterTests {
    private func armed() -> LossCounter {
        var counter = LossCounter()
        counter.recordReceived(isKeyframe: true)
        _ = counter.drain()
        return counter
    }

    @Test func drainsCountsAndResets() {
        var counter = armed()
        for _ in 0..<58 { counter.recordReceived(isKeyframe: false) }
        counter.recordLost()
        counter.recordLost()
        let counts = counter.drain()
        #expect(counts?.received == 58)
        #expect(counts?.lost == 2)
        #expect(counter.drain() == nil)
    }

    @Test func emptyCounterDrainsNothing() {
        var counter = armed()
        #expect(counter.drain() == nil)
    }

    @Test func reportsOnlyLoss() {
        var counter = armed()
        counter.recordLost()
        let counts = counter.drain()
        #expect(counts?.received == 0)
        #expect(counts?.lost == 1)
    }

    @Test func ignoresEverythingBeforeFirstKeyframe() {
        var counter = LossCounter()
        for _ in 0..<53 { counter.recordLost() }
        counter.recordReceived(isKeyframe: false)
        #expect(counter.drain() == nil)
    }

    @Test func startsCountingAtFirstKeyframe() {
        var counter = LossCounter()
        counter.recordLost()
        counter.recordReceived(isKeyframe: true)
        counter.recordLost()
        let counts = counter.drain()
        #expect(counts?.received == 1)
        #expect(counts?.lost == 1)
    }

    @Test func staysArmedAfterDrain() {
        var counter = armed()
        counter.recordLost()
        _ = counter.drain()
        counter.recordLost()
        #expect(counter.drain()?.lost == 1)
    }

    @Test func lossRatioIsLostOverTotal() {
        #expect(LossCounter.lossRatio(received: 49, lost: 1) == 0.02)
        #expect(LossCounter.lossRatio(received: 60, lost: 0) == 0)
        #expect(LossCounter.lossRatio(received: 0, lost: 4) == 1)
    }

    @Test func lossRatioOfEmptyReportIsNil() {
        #expect(LossCounter.lossRatio(received: 0, lost: 0) == nil)
    }

    @Test func lossRatioDoesNotOverflow() {
        #expect(LossCounter.lossRatio(received: .max, lost: .max) == 0.5)
    }
}
