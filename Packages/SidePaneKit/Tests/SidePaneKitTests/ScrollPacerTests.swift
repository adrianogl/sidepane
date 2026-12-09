import Testing
@testable import SidePaneKit

struct ScrollPacerTests {
    let tick: UInt64 = 8_333_333

    func drain(_ pacer: inout ScrollPacer, limit: Int = 1000) -> [(x: Int32, y: Int32)] {
        var out: [(x: Int32, y: Int32)] = []
        while !pacer.isIdle, out.count < limit {
            out.append(pacer.tick(elapsedNanoseconds: tick))
        }
        return out
    }

    @Test func spreadsBurstOverSeveralTicksWithoutLosingPixels() {
        var p = ScrollPacer()
        p.add(deltaX: 0, deltaY: -40)
        p.add(deltaX: 0, deltaY: -40)
        let out = drain(&p)
        #expect(out.count > 3)
        #expect(out.allSatisfy { $0.y <= 0 && $0.x == 0 })
        #expect(abs(out[0].y) < 80)
        #expect(abs(out[0].y) >= abs(out[1].y))
        #expect(out.reduce(0) { $0 + $1.y } == -80)
    }

    @Test func releasesMostOfTheDeltaWithinTwentyFiveMilliseconds() {
        var p = ScrollPacer()
        p.add(deltaX: 100, deltaY: 0)
        let first = (0..<3).reduce(Int32(0)) { sum, _ in sum + p.tick(elapsedNanoseconds: tick).x }
        #expect(first >= 75 && first < 100)
    }

    @Test func keepsFractionsForLaterEvents() {
        var p = ScrollPacer()
        p.add(deltaX: 0.4, deltaY: -0.4)
        #expect(p.isIdle)
        #expect(p.tick(elapsedNanoseconds: tick) == (0, 0))
        p.add(deltaX: 0.4, deltaY: -0.4)
        p.add(deltaX: 0.4, deltaY: -0.4)
        #expect(!p.isIdle)
        let out = drain(&p)
        #expect(out.reduce(0) { $0 + $1.x } == 1)
        #expect(out.reduce(0) { $0 + $1.y } == -1)
    }

    @Test func totalMatchesInputAcrossIrregularArrivals() {
        var p = ScrollPacer()
        var emitted: Int32 = 0
        let deltas: [Float] = [3.7, 12.2, 0, 0, 25.9, 1.1, 0, 7.5, 40.3, 0]
        for delta in deltas {
            p.add(deltaX: 0, deltaY: delta)
            emitted += p.tick(elapsedNanoseconds: tick).y
        }
        emitted += drain(&p).reduce(0) { $0 + $1.y }
        #expect(emitted == Int32(deltas.reduce(0, +).rounded(.towardZero)))
    }

    @Test func zeroElapsedStillMakesProgress() {
        var p = ScrollPacer()
        p.add(deltaX: 0, deltaY: 5)
        #expect(p.tick(elapsedNanoseconds: 0).y == 1)
    }

    @Test func dropsNonFiniteAndClamps() {
        var p = ScrollPacer()
        p.add(deltaX: .nan, deltaY: 3)
        p.add(deltaX: .infinity, deltaY: 3)
        #expect(p.isIdle)
        p.add(deltaX: 1e20, deltaY: -1e20)
        let out = p.tick(elapsedNanoseconds: UInt64.max)
        #expect(out == (Int32.max, Int32.min))
        #expect(p.isIdle)
    }
}
