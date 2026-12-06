import Testing
@testable import SidePaneKit

private let ms: UInt64 = 1_000_000

private func sample(_ phase: TouchPhase, _ time: UInt64, _ x: Double, _ y: Double, touches: Int = 1) -> TouchSample {
    TouchSample(phase: phase, timestamp: time * ms, x: x, y: y, touchCount: touches)
}

struct TrackpadGestureRecognizerTests {
    @Test func quickTapClicksWithoutMovingThePointer() {
        var recognizer = TrackpadGestureRecognizer()
        #expect(recognizer.process(sample(.began, 0, 100, 100)).isEmpty)
        let events = recognizer.process(sample(.ended, 100, 101, 100))
        #expect(events.map(\.kind) == [.pointerDown, .pointerUp])
    }

    @Test func slowTapDoesNothing() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        #expect(recognizer.process(sample(.ended, 600, 100, 100)).isEmpty)
    }

    @Test func oneFingerMovesThePointerRelatively() throws {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        let events = recognizer.process(sample(.moved, 16, 110, 100))
        let move = try #require(events.first)
        #expect(events.count == 1 && move.kind == .pointerMove)
        #expect(move.deltaX > 10 && move.deltaY == 0)
        #expect(move.x == 0 && move.y == 0)
        #expect(recognizer.process(sample(.ended, 40, 110, 100)).isEmpty)
    }

    @Test func fasterMovementGetsMoreGain() {
        let slow = TrackpadAcceleration.gain(distance: 2, seconds: 0.016)
        let fast = TrackpadAcceleration.gain(distance: 40, seconds: 0.016)
        #expect(fast > slow)
        #expect(TrackpadAcceleration.gain(distance: 10_000, seconds: 0.001) == TrackpadConstants.maxGain)
    }

    @Test func movementInsideSlopIsIgnored() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        #expect(recognizer.process(sample(.moved, 16, 102, 101)).isEmpty)
    }

    @Test func tapThenHoldAndMoveDrags() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        _ = recognizer.process(sample(.ended, 80, 100, 100))
        #expect(recognizer.process(sample(.began, 200, 100, 100)).isEmpty)
        let start = recognizer.process(sample(.moved, 230, 120, 100))
        #expect(start.map(\.kind) == [.pointerDown, .pointerMove])
        #expect(recognizer.isDragging)
        #expect(recognizer.process(sample(.moved, 250, 130, 100)).map(\.kind) == [.pointerMove])
        #expect(recognizer.process(sample(.ended, 300, 130, 100)).map(\.kind) == [.pointerUp])
    }

    @Test func twoQuickTapsMakeTwoClicks() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        let first = recognizer.process(sample(.ended, 80, 100, 100))
        _ = recognizer.process(sample(.began, 150, 100, 100))
        let second = recognizer.process(sample(.ended, 220, 100, 100))
        #expect(first.map(\.kind) == [.pointerDown, .pointerUp])
        #expect(second.map(\.kind) == [.pointerDown, .pointerUp])
    }

    @Test func secondTouchAfterDoubleTapWindowIsAPlainMove() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        _ = recognizer.process(sample(.ended, 80, 100, 100))
        _ = recognizer.process(sample(.began, 800, 100, 100))
        #expect(recognizer.process(sample(.moved, 820, 120, 100)).map(\.kind) == [.pointerMove])
    }

    @Test func twoFingerTapIsSecondaryClick() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        _ = recognizer.process(sample(.began, 20, 110, 100, touches: 2))
        #expect(recognizer.process(sample(.ended, 120, 110, 100)).map(\.kind) == [.pointerSecondaryClick])
    }

    @Test func twoFingersScrollByFingerTravel() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100, touches: 2))
        #expect(recognizer.process(sample(.moved, 16, 100, 104, touches: 2)).isEmpty)
        let first = recognizer.process(sample(.moved, 32, 100, 112, touches: 2))
        #expect(first.map(\.kind) == [.scroll] && first.first?.deltaY == 12)
        let second = recognizer.process(sample(.moved, 48, 100, 120, touches: 2))
        #expect(second.first?.deltaY == 8)
        #expect(recognizer.process(sample(.moved, 60, 100, 200, touches: 1)).isEmpty)
        #expect(recognizer.process(sample(.ended, 400, 100, 120)).isEmpty)
    }

    @Test func secondFingerDuringDragReleasesTheButton() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        _ = recognizer.process(sample(.ended, 80, 100, 100))
        _ = recognizer.process(sample(.began, 200, 100, 100))
        _ = recognizer.process(sample(.moved, 230, 120, 100))
        #expect(recognizer.process(sample(.began, 260, 120, 100, touches: 2)).map(\.kind) == [.pointerUp])
    }

    @Test func threeFingersAreLeftToThePanel() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100, touches: 3))
        #expect(recognizer.process(sample(.moved, 16, 200, 100, touches: 3)).isEmpty)
        #expect(recognizer.process(sample(.ended, 60, 200, 100)).isEmpty)
        _ = recognizer.process(sample(.began, 100, 100, 100))
        #expect(recognizer.process(sample(.ended, 150, 100, 100)).map(\.kind) == [.pointerDown, .pointerUp])
    }

    @Test func cancelReleasesAnActiveDrag() {
        var recognizer = TrackpadGestureRecognizer()
        _ = recognizer.process(sample(.began, 0, 100, 100))
        _ = recognizer.process(sample(.ended, 80, 100, 100))
        _ = recognizer.process(sample(.began, 200, 100, 100))
        _ = recognizer.process(sample(.moved, 230, 120, 100))
        #expect(recognizer.cancel(timestamp: 300 * ms).map(\.kind) == [.pointerUp])
        #expect(recognizer.cancel(timestamp: 310 * ms).isEmpty)
    }
}
