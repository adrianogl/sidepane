import Testing
@testable import SidePaneKit

struct ClockSyncTests {
    @Test func symmetricDelayGivesExactOffset() {
        var sync = ClockSync()
        #expect(sync.offset == nil)
        #expect(sync.hostToClient(1) == nil)
        let r1 = sync.record(t0: 1_000, t1: 1_000_000 + 1_000 + 500, t2: 2_000)
        #expect(r1)
        #expect(sync.offset == 1_000_000)
        #expect(sync.bestRTT == 1_000)
        #expect(sync.hostToClient(5_000_000) == 4_000_000)
    }

    @Test func minRTTSampleWins() {
        var sync = ClockSync()
        sync.record(t0: 0, t1: 5_000_000 + 40_000_000, t2: 80_000_000)
        sync.record(t0: 100, t1: 5_000_000 + 100 + 500, t2: 1_100)
        sync.record(t0: 0, t1: 5_000_000 + 10_000_000, t2: 30_000_000)
        #expect(sync.bestRTT == 1_000)
        #expect(sync.offset == 5_000_000)
    }

    @Test func negativeOffset() {
        var sync = ClockSync()
        sync.record(t0: 10_000_000, t1: 10_000_500 - 2_000_000, t2: 10_001_000)
        #expect(sync.offset == -2_000_000)
        #expect(sync.hostToClient(1_000_000) == 3_000_000)
    }

    @Test func ringBufferReplacesOldSamples() {
        var sync = ClockSync()
        sync.record(t0: 0, t1: 500, t2: 1_000)
        #expect(sync.bestRTT == 1_000)
        for _ in 0..<ClockConstants.sampleCapacity {
            sync.record(t0: 0, t1: 7_000 + 1_000, t2: 2_000)
        }
        #expect(sync.bestRTT == 2_000)
        #expect(sync.offset == 7_000)
    }

    @Test func rejectsInvalidSamples() {
        var sync = ClockSync()
        let a = sync.record(t0: 100, t1: 50, t2: 99)
        #expect(!a)
        let b = sync.record(t0: 0, t1: 0, t2: 500_000_001)
        #expect(!b)
        #expect(sync.offset == nil)
        let r2 = sync.record(t0: 0, t1: 0, t2: 500_000_000)
        #expect(r2)
        #expect(sync.offset != nil)
    }

    @Test func hostToClientReturnsNilOnUnderflow() {
        var sync = ClockSync()
        sync.record(t0: 0, t1: 1_000 + 500, t2: 1_000)
        #expect(sync.hostToClient(500) == nil)
    }
}

struct LatencyStatsTests {
    @Test func emptyHasNoPercentiles() {
        let stats = LatencyStats()
        #expect(stats.p50 == nil)
        #expect(stats.p95 == nil)
    }

    @Test func percentilesOverOneToHundred() {
        var stats = LatencyStats()
        for value in (1...100).reversed() { stats.record(UInt64(value)) }
        #expect(stats.p50 == 50)
        #expect(stats.p95 == 95)
        #expect(stats.sampleCount == 100)
    }

    @Test func windowRolloverDropsOldest() {
        var stats = LatencyStats(capacity: 10)
        for _ in 0..<10 { stats.record(1_000) }
        for _ in 0..<10 { stats.record(10) }
        #expect(stats.sampleCount == 10)
        #expect(stats.p95 == 10)
        #expect(stats.p50 == 10)
    }

    @Test func defaultCapacityIs600() {
        var stats = LatencyStats()
        for value in 0..<1_000 { stats.record(UInt64(value)) }
        #expect(stats.sampleCount == 600)
        #expect(stats.percentile(0) == 400)
    }
}
