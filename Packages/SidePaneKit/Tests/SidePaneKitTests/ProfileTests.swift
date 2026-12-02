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
