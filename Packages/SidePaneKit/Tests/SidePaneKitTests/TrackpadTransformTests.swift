import Testing
@testable import SidePaneKit

struct TrackpadTransformTests {
    @Test func pinchEmitsRelativeMagnification() throws {
        var t = TrackpadTransform()
        let firstEvent = t.pinch(.began, scale: 1.1, x: 0.25, y: 0.5, timestamp: 1)
        let first = try #require(firstEvent)
        #expect(first.kind == .magnify && abs(first.deltaX - 0.1) < 0.0001)
        #expect(first.x == 0.25 && first.y == 0.5)
        let secondEvent = t.pinch(.moved, scale: 1.21, x: 0.25, y: 0.5, timestamp: 2)
        let second = try #require(secondEvent)
        #expect(abs(second.deltaX - 0.1) < 0.0001)
        let thirdEvent = t.pinch(.moved, scale: 0.605, x: 0.25, y: 0.5, timestamp: 3)
        let third = try #require(thirdEvent)
        #expect(abs(third.deltaX + 0.5) < 0.0001)
        #expect(t.pinch(.moved, scale: 0.605, x: 0.25, y: 0.5, timestamp: 4) == nil)
        let endEvent = t.pinch(.ended, scale: 0.605, x: 0.25, y: 0.5, timestamp: 5)
        let end = try #require(endEvent)
        #expect(end.kind == .gestureEnd && end.deltaX == 0)
    }

    @Test func rotationEmitsCounterclockwisePositiveDegrees() throws {
        var t = TrackpadTransform()
        let firstEvent = t.rotation(.began, radians: -.pi / 18, x: 0.5, y: 0.5, timestamp: 1)
        let first = try #require(firstEvent)
        #expect(first.kind == .rotate && abs(first.deltaX - 10) < 0.001)
        let secondEvent = t.rotation(.moved, radians: -.pi / 6, x: 0.5, y: 0.5, timestamp: 2)
        let second = try #require(secondEvent)
        #expect(abs(second.deltaX - 20) < 0.001)
        let backEvent = t.rotation(.moved, radians: 0, x: 0.5, y: 0.5, timestamp: 3)
        let back = try #require(backEvent)
        #expect(abs(back.deltaX + 30) < 0.001)
    }

    @Test func gestureEndOnlyOnceWhenBothRecognizersEnd() {
        var t = TrackpadTransform()
        _ = t.pinch(.began, scale: 1.2, x: 0.5, y: 0.5, timestamp: 1)
        _ = t.rotation(.began, radians: 0.3, x: 0.5, y: 0.5, timestamp: 1)
        #expect(t.pinch(.ended, scale: 1.2, x: 0.5, y: 0.5, timestamp: 2) == nil)
        #expect(t.rotation(.ended, radians: 0.3, x: 0.5, y: 0.5, timestamp: 2)?.kind == .gestureEnd)
        #expect(t.rotation(.cancelled, radians: 0.3, x: 0.5, y: 0.5, timestamp: 3) == nil)
        #expect(t.pinch(.cancelled, scale: 1.2, x: 0.5, y: 0.5, timestamp: 3) == nil)
    }

    @Test func endWithoutMovementEmitsNothing() {
        var t = TrackpadTransform()
        #expect(t.pinch(.began, scale: 1, x: 0.5, y: 0.5, timestamp: 1) == nil)
        #expect(t.pinch(.ended, scale: 1, x: 0.5, y: 0.5, timestamp: 2) == nil)
    }

    @Test func newGestureStartsFromUnitScale() throws {
        var t = TrackpadTransform()
        _ = t.pinch(.began, scale: 2, x: 0.5, y: 0.5, timestamp: 1)
        _ = t.pinch(.ended, scale: 2, x: 0.5, y: 0.5, timestamp: 2)
        let nextEvent = t.pinch(.began, scale: 1.5, x: 0.5, y: 0.5, timestamp: 3)
        let next = try #require(nextEvent)
        #expect(abs(next.deltaX - 0.5) < 0.0001)
    }
}
