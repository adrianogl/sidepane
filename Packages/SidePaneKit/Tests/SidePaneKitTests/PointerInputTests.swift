import Testing
@testable import SidePaneKit

struct ScrollMomentumTests {
    let millisecond: UInt64 = 1_000_000

    func scroll(_ t: UInt64, _ dx: Float, _ dy: Float) -> InputEvent {
        InputEvent(kind: .scroll, x: 0.4, y: 0.6, deltaX: dx, deltaY: dy, timestamp: t)
    }

    func flick(_ momentum: inout ScrollMomentum, until end: UInt64) {
        var t: UInt64 = 0
        while t <= end {
            momentum.track(scroll(t, 0, -16))
            t += 16 * millisecond
        }
    }

    @Test func fastFlickKeepsScrollingInSameDirectionAndDecays() {
        var m = ScrollMomentum()
        flick(&m, until: 160 * millisecond)
        m.release(timestamp: 170 * millisecond)
        #expect(m.isActive)
        var t = 170 * millisecond
        var deltas: [Float] = []
        while m.isActive, deltas.count < 1000 {
            t += 16 * millisecond
            guard let event = m.step(timestamp: t) else { break }
            #expect(event.kind == .scroll && event.x == 0.4 && event.y == 0.6)
            #expect(event.deltaX == 0)
            deltas.append(event.deltaY)
        }
        #expect(!m.isActive)
        #expect(deltas.count > 10 && deltas.count < 1000)
        #expect(deltas.allSatisfy { $0 <= 0 })
        #expect(abs(deltas[0]) > abs(deltas[deltas.count - 1]))
    }

    @Test func pauseBeforeLiftingCancelsMomentum() {
        var m = ScrollMomentum()
        flick(&m, until: 160 * millisecond)
        m.release(timestamp: 400 * millisecond)
        #expect(!m.isActive)
        #expect(m.step(timestamp: 420 * millisecond) == nil)
    }

    @Test func slowDragHasNoMomentum() {
        var m = ScrollMomentum()
        var t: UInt64 = 0
        while t <= 160 * millisecond {
            m.track(scroll(t, 0.5, 0))
            t += 16 * millisecond
        }
        m.release(timestamp: 170 * millisecond)
        #expect(!m.isActive)
    }

    @Test func ignoresNonScrollEventsAndStops() {
        var m = ScrollMomentum()
        m.track(InputEvent(kind: .touchMove, x: 0, y: 0, timestamp: 0))
        m.release(timestamp: millisecond)
        #expect(!m.isActive)
        flick(&m, until: 160 * millisecond)
        m.release(timestamp: 170 * millisecond)
        m.stop()
        #expect(!m.isActive)
        #expect(m.step(timestamp: 200 * millisecond) == nil)
    }

    @Test func capsSpeed() {
        var m = ScrollMomentum()
        m.track(scroll(0, 0, 0))
        m.track(scroll(millisecond, 0, 1000))
        m.track(scroll(2 * millisecond, 0, 1000))
        m.release(timestamp: 2 * millisecond)
        let event = m.step(timestamp: 1002 * millisecond)
        #expect(event != nil)
        #expect(event?.deltaY ?? 0 <= 8000.5)
    }
}

struct ScrollAccumulatorTests {
    @Test func carriesFractionsAcrossEvents() {
        var a = ScrollAccumulator()
        #expect(a.consume(deltaX: 0.4, deltaY: -0.4) == (0, 0))
        #expect(a.consume(deltaX: 0.4, deltaY: -0.4) == (0, 0))
        #expect(a.consume(deltaX: 0.4, deltaY: -0.4) == (1, -1))
        #expect(a.consume(deltaX: 10.1, deltaY: -10.1) == (10, -10))
    }

    @Test func keepsFingerDirection() {
        var a = ScrollAccumulator()
        #expect(a.consume(deltaX: 12, deltaY: -30) == (12, -30))
    }

    @Test func dropsNonFiniteAndClamps() {
        var a = ScrollAccumulator()
        #expect(a.consume(deltaX: .nan, deltaY: 3) == (0, 0))
        #expect(a.consume(deltaX: .infinity, deltaY: 3) == (0, 0))
        #expect(a.consume(deltaX: 1e20, deltaY: -1e20) == (Int32.max, Int32.min))
        a.reset()
        #expect(a.consume(deltaX: 0.5, deltaY: 0) == (0, 0))
    }
}

struct ClickCounterTests {
    let interval: UInt64 = 500_000_000

    @Test func countsQuickTapsAtSamePlace() {
        var c = ClickCounter()
        #expect(c.register(x: 100, y: 100, timestamp: 0, interval: interval) == 1)
        #expect(c.register(x: 105, y: 103, timestamp: 300_000_000, interval: interval) == 2)
        #expect(c.register(x: 100, y: 100, timestamp: 600_000_000, interval: interval) == 3)
    }

    @Test func restartsWhenSlowOrFar() {
        var c = ClickCounter()
        _ = c.register(x: 100, y: 100, timestamp: 0, interval: interval)
        #expect(c.register(x: 100, y: 100, timestamp: 600_000_000, interval: interval) == 1)
        #expect(c.register(x: 140, y: 100, timestamp: 700_000_000, interval: interval) == 1)
        c.reset()
        #expect(c.register(x: 140, y: 100, timestamp: 800_000_000, interval: interval) == 1)
    }
}
