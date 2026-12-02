import Testing
@testable import SidePaneKit

struct InputMappingTests {
    let mapping = InputMapping(frame: DisplayFrame(x: -1366, y: 0, width: 1366, height: 1024))

    @Test func cornersAndCenter() {
        #expect(mapping.point(x: 0, y: 0) == (-1366, 0))
        #expect(mapping.point(x: 1, y: 1) == (0, 1024))
        #expect(mapping.point(x: 0.5, y: 0.5) == (-683, 512))
    }

    @Test func clampsOutOfRange() {
        #expect(mapping.point(x: -3, y: 9) == (-1366, 1024))
        let n = mapping.normalized(pointX: 500, pointY: -20)
        #expect(n.x == 1 && n.y == 0)
    }

    @Test func roundTripWithinHalfPoint() {
        var px = -1366.0
        while px <= 0 {
            var py = 0.0
            while py <= 1024 {
                let n = mapping.normalized(pointX: px, pointY: py)
                let back = mapping.point(x: n.x, y: n.y)
                #expect(abs(back.x - px) < 0.5)
                #expect(abs(back.y - py) < 0.5)
                py += 37
            }
            px += 41
        }
    }

    @Test func pointForEvent() {
        let event = InputEvent(kind: .touchDown, x: 0.25, y: 0.5, timestamp: 0)
        #expect(mapping.point(for: event) == (-1366 + 341.5, 512))
    }
}

struct TouchGestureClassifierTests {
    func make() -> TouchGestureClassifier { TouchGestureClassifier(viewWidth: 1000, viewHeight: 500) }
    func sample(_ phase: TouchPhase, _ t: UInt64, _ x: Double, _ y: Double, _ n: Int = 1) -> TouchSample {
        TouchSample(phase: phase, timestamp: t, x: x, y: y, touchCount: n)
    }

    @Test func tap() {
        var c = make()
        let r1 = c.process(sample(.began, 0, 100, 50))
        #expect(r1.count == 0)
        let out = c.process(sample(.ended, 100_000_000, 100, 50)).events
        #expect(out.map(\.kind) == [.touchDown, .touchUp])
        #expect(out[0].x == 0.1 && out[0].y == 0.1)
    }

    @Test func movementWithinSlopIsStillTap() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        let r2 = c.process(sample(.moved, 10, 104, 54))
        #expect(r2.count == 0)
        let r3 = c.process(sample(.moved, 20, 106, 50))
        #expect(r3.count == 0)
        let r4 = c.process(sample(.ended, 30, 106, 50))
        #expect(r4.events.map(\.kind) == [.touchDown, .touchUp])
    }

    @Test func dragBeyondSlop() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        let first = c.process(sample(.moved, 10, 107, 50)).events
        #expect(first.map(\.kind) == [.touchDown, .touchMove])
        #expect(first[0].x == 0.1)
        let r5 = c.process(sample(.moved, 20, 200, 50))
        #expect(r5.events.map(\.kind) == [.touchMove])
        let r6 = c.process(sample(.ended, 30, 200, 50))
        #expect(r6.events.map(\.kind) == [.touchUp])
    }

    @Test func longPressViaTickEmitsOnlySecondaryClick() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        let r7 = c.tick(timestamp: 499_999_999)
        #expect(r7.count == 0)
        let r8 = c.tick(timestamp: 500_000_000)
        #expect(r8.events.map(\.kind) == [.secondaryClick])
        let r9 = c.process(sample(.ended, 600_000_000, 100, 50))
        #expect(r9.count == 0)
    }

    @Test func longPressViaEndedWithoutTick() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        let r10 = c.process(sample(.ended, 700_000_000, 100, 50))
        #expect(r10.events.map(\.kind) == [.secondaryClick])
    }

    @Test func movingBeyondSlopCancelsLongPress() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        let r11 = c.process(sample(.moved, 600_000_000, 120, 50))
        #expect(r11.events.map(\.kind) == [.touchDown, .touchMove])
    }

    @Test func twoFingerPanScrolls() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        let r12 = c.process(sample(.began, 5, 100, 50, 2))
        #expect(r12.count == 0)
        let out = c.process(sample(.moved, 10, 110, 40, 2)).events
        #expect(out.count == 1)
        #expect(out[0].kind == .scroll && out[0].deltaX == 10 && out[0].deltaY == -10)
        let r13 = c.process(sample(.ended, 20, 110, 40, 2))
        #expect(r13.count == 0)
        let r14 = c.process(sample(.moved, 30, 500, 40, 1))
        #expect(r14.count == 0)
    }

    @Test func secondFingerDuringDragReleasesButton() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 10, 150, 50))
        let r15 = c.process(sample(.began, 20, 150, 50, 2))
        #expect(r15.events.map(\.kind) == [.touchUp])
    }

    @Test func threeFingersAreIgnoredUntilAllLift() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.began, 5, 100, 50, 2))
        let r1 = c.process(sample(.began, 10, 100, 50, 3))
        #expect(r1.count == 0)
        #expect(c.process(sample(.moved, 20, 300, 200, 3)).count == 0)
        #expect(c.process(sample(.began, 25, 300, 200, 2)).count == 0)
        #expect(c.process(sample(.moved, 30, 400, 200, 2)).count == 0)
        #expect(c.tick(timestamp: 900_000_000).count == 0)
        #expect(c.process(sample(.ended, 40, 400, 200, 3)).count == 0)
        _ = c.process(sample(.began, 1_000_000_000, 100, 50))
        let tap = c.process(sample(.ended, 1_100_000_000, 100, 50))
        #expect(tap.events.map(\.kind) == [.touchDown, .touchUp])
    }

    @Test func thirdFingerDuringDragReleasesButton() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 10, 150, 50))
        let out = c.process(sample(.began, 20, 150, 50, 3))
        #expect(out.events.map(\.kind) == [.touchUp])
        #expect(c.process(sample(.moved, 30, 300, 50, 3)).count == 0)
    }

    @Test func cancelDuringDragReleasesButton() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 10, 150, 50))
        let out = c.process(sample(.cancelled, 20, 150, 50)).events
        #expect(out.map(\.kind) == [.touchUp])
        #expect(out[0].x == 0.15)
    }

    @Test func cancelBeforeTapEmitsNothing() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        #expect(c.process(sample(.cancelled, 10, 100, 50)).count == 0)
        #expect(c.tick(timestamp: 900_000_000).count == 0)
        #expect(c.process(sample(.ended, 20, 100, 50)).count == 0)
    }

    @Test func clampsOutOfViewLocations() {
        var c = make()
        _ = c.process(sample(.began, 0, -50, 900))
        let out = c.process(sample(.ended, 10, -50, 900)).events
        #expect(out[0].x == 0 && out[0].y == 1)
    }
}
