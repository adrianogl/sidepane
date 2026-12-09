import Foundation
import Testing
@testable import SidePaneKit

struct TouchGestureClassifierTests {
    let ms: UInt64 = 1_000_000
    func make() -> TouchGestureClassifier { TouchGestureClassifier(viewWidth: 1000, viewHeight: 500) }
    func sample(_ phase: TouchPhase, _ t: UInt64, _ x: Double, _ y: Double, _ n: Int = 1) -> TouchSample {
        TouchSample(phase: phase, timestamp: t, x: x, y: y, touchCount: n)
    }

    func pair(_ phase: TouchPhase, _ t: UInt64, _ x: Double, _ y: Double, span: Double, degrees: Double = 0) -> TouchSample {
        TouchSample(phase: phase, timestamp: t, x: x, y: y, touchCount: 2, span: span, angle: degrees * .pi / 180)
    }

    func startPair(_ c: inout TouchGestureClassifier, span: Double = 100, degrees: Double = 0) {
        _ = c.process(sample(.began, 0, 500, 250))
        #expect(c.process(pair(.began, 1, 500, 250, span: span, degrees: degrees)).events.map(\.kind) == [.touchMove])
    }

    func kinds(_ outputs: [GestureOutput]) -> [InputEvent.Kind] {
        outputs.flatMap(\.events).map(\.kind)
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
        let first = c.process(sample(.moved, 120 * ms, 107, 50)).events
        #expect(first.map(\.kind) == [.touchDown, .touchMove])
        #expect(first[0].x == 0.1)
        let r5 = c.process(sample(.moved, 130 * ms, 200, 50))
        #expect(r5.events.map(\.kind) == [.touchMove])
        let r6 = c.process(sample(.ended, 140 * ms, 200, 50))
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
        #expect(r12.events.map(\.kind) == [.touchMove])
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
        _ = c.process(sample(.moved, 120 * ms, 150, 50))
        let r15 = c.process(sample(.began, 200 * ms, 150, 50, 2))
        #expect(r15.events.map(\.kind) == [.touchUp, .touchMove])
    }

    @Test func fourFingersAreIgnoredUntilAllLift() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.began, 5, 100, 50, 2))
        _ = c.process(sample(.began, 8, 100, 50, 3))
        let r1 = c.process(sample(.began, 10, 100, 50, 4))
        #expect(r1.count == 0)
        #expect(c.process(sample(.moved, 20, 300, 50, 4)).count == 0)
        #expect(c.process(sample(.began, 25, 300, 50, 3)).count == 0)
        #expect(c.process(sample(.moved, 30, 400, 50, 3)).count == 0)
        #expect(c.tick(timestamp: 900_000_000).count == 0)
        #expect(c.process(sample(.ended, 40, 400, 50, 4)).count == 0)
        _ = c.process(sample(.began, 1_000_000_000, 100, 50))
        let tap = c.process(sample(.ended, 1_100_000_000, 100, 50))
        #expect(tap.events.map(\.kind) == [.touchDown, .touchUp])
    }

    @Test func thirdFingerDuringDragReleasesButton() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 120 * ms, 150, 50))
        let out = c.process(sample(.began, 200 * ms, 150, 50, 3))
        #expect(out.events.map(\.kind) == [.touchUp])
        #expect(c.process(sample(.moved, 210 * ms, 170, 50, 3)).count == 0)
    }

    @Test func cancelDuringDragReleasesButton() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 120 * ms, 150, 50))
        let out = c.process(sample(.cancelled, 200 * ms, 150, 50)).events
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

    @Test func pinchEmitsMagnifyAndNoScroll() {
        var c = make()
        startPair(&c)
        var outputs: [GestureOutput] = []
        outputs.append(c.process(pair(.moved, 10, 500, 250, span: 104)))
        outputs.append(c.process(pair(.moved, 20, 501, 250, span: 110)))
        outputs.append(c.process(pair(.moved, 30, 501, 251, span: 121)))
        outputs.append(c.process(pair(.moved, 40, 501, 251, span: 60.5)))
        let events = outputs.flatMap(\.events)
        #expect(events.allSatisfy { $0.kind == .magnify })
        #expect(events.count == 3)
        #expect(abs(events[0].deltaX - 0.1) < 0.0001)
        #expect(abs(events[1].deltaX - 0.1) < 0.0001)
        #expect(abs(events[2].deltaX + 0.5) < 0.0001)
        #expect(events[0].x == 0.501 && events[0].y == 0.5)
        let end = c.process(pair(.ended, 50, 501, 251, span: 60.5)).events
        #expect(end.map(\.kind) == [.gestureEnd])
    }

    @Test func translationScrollsWithoutMagnify() {
        var c = make()
        startPair(&c)
        #expect(c.process(pair(.moved, 10, 505, 250, span: 100)).count == 0)
        let first = c.process(pair(.moved, 20, 512, 250, span: 100)).events
        #expect(first.map(\.kind) == [.scroll])
        #expect(first[0].deltaX == 12 && first[0].deltaY == 0)
        let next = c.process(pair(.moved, 30, 512, 280, span: 100)).events
        #expect(next.map(\.kind) == [.scroll])
        #expect(next[0].deltaX == 0 && next[0].deltaY == 30)
        #expect(c.process(pair(.ended, 40, 512, 280, span: 100)).count == 0)
    }

    @Test func scrollWithSmallSpanVariationStaysScroll() {
        var c = make()
        startPair(&c)
        var outputs: [GestureOutput] = []
        var y = 250.0
        for step in 1...20 {
            y -= 6
            let span = step.isMultiple(of: 2) ? 105.0 : 96.0
            outputs.append(c.process(pair(.moved, UInt64(step * 10), 500, y, span: span)))
        }
        let all = kinds(outputs)
        #expect(!all.isEmpty)
        #expect(all.allSatisfy { $0 == .scroll })
        let total = outputs.flatMap(\.events).reduce(Float(0)) { $0 + $1.deltaY }
        #expect(total == -120)
    }

    @Test func rotationEmitsCounterclockwisePositiveDegrees() {
        var c = make()
        startPair(&c)
        var outputs: [GestureOutput] = []
        for step in 1...6 {
            outputs.append(c.process(pair(.moved, UInt64(step * 10), 500, 250, span: 100, degrees: Double(-5 * step))))
        }
        let events = outputs.flatMap(\.events)
        #expect(events.allSatisfy { $0.kind == .rotate })
        #expect(events.allSatisfy { $0.deltaX > 0 })
        let total = events.reduce(Float(0)) { $0 + $1.deltaX }
        #expect(abs(total - 30) < 0.001)
        #expect(c.process(pair(.ended, 70, 500, 250, span: 100, degrees: -30)).events.map(\.kind) == [.gestureEnd])
    }

    @Test func rotationWithSpanJitterEmitsOnlyRotate() {
        var c = make()
        startPair(&c)
        var outputs: [GestureOutput] = []
        for step in 1...8 {
            let span = step.isMultiple(of: 2) ? 103.0 : 97.0
            outputs.append(c.process(pair(.moved, UInt64(step * 10), 500, 250, span: span, degrees: Double(-5 * step))))
        }
        let all = kinds(outputs)
        #expect(!all.isEmpty)
        #expect(all.allSatisfy { $0 == .rotate })
    }

    @Test func pinchWithAngleDriftEmitsOnlyMagnify() {
        var c = make()
        startPair(&c)
        var outputs: [GestureOutput] = []
        for step in 1...8 {
            outputs.append(c.process(pair(.moved, UInt64(step * 10), 500, 250, span: 100 + Double(step) * 8, degrees: Double(-2 * step))))
        }
        let all = kinds(outputs)
        #expect(!all.isEmpty)
        #expect(all.allSatisfy { $0 == .magnify })
    }

    @Test func rotationAcrossHalfTurnDoesNotJump() {
        var c = make()
        startPair(&c, degrees: 165)
        var outputs: [GestureOutput] = []
        for (step, degrees) in [170.0, 175, 180, -175, -170, -165].enumerated() {
            outputs.append(c.process(pair(.moved, UInt64(step * 10 + 10), 500, 250, span: 100, degrees: degrees)))
        }
        let events = outputs.flatMap(\.events)
        #expect(events.allSatisfy { $0.kind == .rotate && abs($0.deltaX) <= 15.001 })
        let total = events.reduce(Float(0)) { $0 + $1.deltaX }
        #expect(abs(total + 30) < 0.001)
    }

    @Test func threeFingerSwipeLeftEmitsOneSpaceSwipe() {
        var c = make()
        _ = c.process(sample(.began, 0, 500, 250))
        _ = c.process(sample(.began, 1, 500, 250, 2))
        #expect(c.process(sample(.began, 2, 500, 250, 3)).count == 0)
        var outputs: [GestureOutput] = []
        for step in 1...8 {
            outputs.append(c.process(sample(.moved, UInt64(step * 10), 500 - Double(step * 10), 252, 3)))
        }
        outputs.append(c.process(sample(.ended, 100, 420, 252, 3)))
        let events = outputs.flatMap(\.events)
        #expect(events.count == 1)
        #expect(events[0].kind == .spaceSwipe)
        #expect(events[0].deltaX == -1 && events[0].deltaY == 0)
        #expect(events[0].x == 0.5 && events[0].y == 0.5)
    }

    @Test func threeFingerSwipeUpAndDown() {
        var up = make()
        _ = up.process(sample(.began, 0, 500, 250, 3))
        let upEvents = up.process(sample(.moved, 10, 505, 180, 3)).events
        #expect(upEvents.count == 1 && upEvents[0].deltaX == 0 && upEvents[0].deltaY == -1)
        var down = make()
        _ = down.process(sample(.began, 0, 500, 250, 3))
        let downEvents = down.process(sample(.moved, 10, 500, 320, 3)).events
        #expect(downEvents.count == 1 && downEvents[0].deltaX == 0 && downEvents[0].deltaY == 1)
    }

    @Test func shortThreeFingerMoveEmitsNothing() {
        var c = make()
        _ = c.process(sample(.began, 0, 500, 250, 3))
        #expect(c.process(sample(.moved, 10, 480, 250, 3)).count == 0)
        #expect(c.process(sample(.ended, 20, 480, 250, 3)).count == 0)
    }

    @Test func diagonalThreeFingerMoveEmitsNothing() {
        var c = make()
        _ = c.process(sample(.began, 0, 500, 250, 3))
        #expect(c.process(sample(.moved, 10, 430, 185, 3)).count == 0)
        #expect(c.process(sample(.moved, 20, 400, 160, 3)).count == 0)
        #expect(c.process(sample(.ended, 30, 400, 160, 3)).count == 0)
    }

    @Test func thirdFingerDuringPinchEndsGesture() {
        var c = make()
        startPair(&c)
        #expect(kinds([c.process(pair(.moved, 10, 500, 250, span: 120))]) == [.magnify])
        let out = c.process(sample(.began, 20, 500, 250, 3)).events
        #expect(out.map(\.kind) == [.gestureEnd])
        #expect(c.process(sample(.moved, 30, 510, 250, 3)).count == 0)
    }

    @Test func cancelDuringPinchEndsGesture() {
        var c = make()
        startPair(&c)
        _ = c.process(pair(.moved, 10, 500, 250, span: 120))
        #expect(c.process(pair(.cancelled, 20, 500, 250, span: 120)).events.map(\.kind) == [.gestureEnd])
    }

    @Test func secondFingerLandingLateDuringMovementScrollsWithoutClick() {
        for delay: UInt64 in [30, 50, 80] {
            var c = make()
            var outputs = [c.process(sample(.began, 0, 100, 300))]
            var t: UInt64 = 0
            var y = 300.0
            while t + 8 * ms < delay * ms {
                t += 8 * ms
                y -= 4
                outputs.append(c.process(sample(.moved, t, 100, y)))
            }
            outputs.append(c.process(pair(.began, delay * ms, 120, y, span: 40)))
            for step in 1...10 {
                outputs.append(c.process(pair(.moved, delay * ms + UInt64(step) * 8 * ms, 120, y - Double(step) * 6, span: 40)))
            }
            let all = kinds(outputs)
            #expect(!all.contains(.touchDown), "delay \(delay) ms")
            #expect(all.contains(.scroll), "delay \(delay) ms")
        }
    }

    @Test func remainingFingerAfterScrollNeverDrags() {
        for lead: UInt64 in [20, 40, 60] {
            var c = make()
            _ = c.process(sample(.began, 0, 100, 300))
            _ = c.process(pair(.began, 40 * ms, 110, 300, span: 40))
            var outputs: [GestureOutput] = []
            for step in 1...10 {
                outputs.append(c.process(pair(.moved, 40 * ms + UInt64(step) * 8 * ms, 110, 300 - Double(step) * 6, span: 40)))
            }
            let liftAt = 130 * ms
            outputs.append(c.process(pair(.ended, liftAt, 110, 240, span: 40)))
            for step in 1...5 {
                outputs.append(c.process(sample(.moved, liftAt + UInt64(step) * lead * ms / 5, 110, 240 - Double(step) * 10)))
                outputs.append(c.tick(timestamp: liftAt + UInt64(step) * lead * ms / 5))
            }
            outputs.append(c.process(sample(.ended, liftAt + lead * ms, 110, 190)))
            outputs.append(c.tick(timestamp: liftAt + 900 * ms))
            let all = kinds(outputs)
            #expect(!all.contains(.touchDown), "lead \(lead) ms")
            #expect(!all.contains(.secondaryClick), "lead \(lead) ms")
        }
    }

    @Test func dragThatMovesInsideSecondFingerWindowStartsOnTick() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        #expect(c.process(sample(.moved, 40 * ms, 130, 50)).count == 0)
        #expect(c.tick(timestamp: 90 * ms).count == 0)
        let out = c.tick(timestamp: 100 * ms).events
        #expect(out.map(\.kind) == [.touchDown, .touchMove])
        #expect(out[0].x == 0.1 && out[1].x == 0.13)
        #expect(c.tick(timestamp: 600 * ms).count == 0)
        #expect(c.process(sample(.ended, 700 * ms, 130, 50)).events.map(\.kind) == [.touchUp])
    }

    @Test func quickSwipeInsideWindowIsDragNotClick() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 30 * ms, 160, 50))
        let out = c.process(sample(.ended, 60 * ms, 200, 50)).events
        #expect(out.map(\.kind) == [.touchDown, .touchUp])
        #expect(out[0].x == 0.1 && out[1].x == 0.2)
    }

    @Test func movedFingerHeldStillDoesNotRightClick() {
        var c = make()
        _ = c.process(sample(.began, 0, 100, 50))
        _ = c.process(sample(.moved, 20 * ms, 120, 50))
        _ = c.tick(timestamp: 100 * ms)
        #expect(c.tick(timestamp: 600 * ms).count == 0)
        #expect(c.process(sample(.ended, 700 * ms, 120, 50)).events.map(\.kind) == [.touchUp])
    }
}
