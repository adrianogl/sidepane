import Testing
@testable import SidePaneKit

struct PresentationTimelineTests {
    private let ms: UInt64 = 1_000_000

    private func next(_ timeline: inout PresentationTimeline, _ captureTimestamp: UInt64) -> UInt64 {
        timeline.presentationTime(forCapture: captureTimestamp)
    }

    @Test func firstFrameStartsAtCaptureTime() {
        var timeline = PresentationTimeline()
        #expect(next(&timeline, 5_000 * ms) == 5_000 * ms)
    }

    @Test func followsCaptureClockForRegularFrames() {
        var timeline = PresentationTimeline()
        _ = next(&timeline, 1_000 * ms)
        #expect(next(&timeline, 1_016 * ms) == 1_016 * ms)
        #expect(next(&timeline, 1_033 * ms) == 1_033 * ms)
    }

    @Test func clampsLongPauseToMaximumGap() {
        var timeline = PresentationTimeline()
        _ = next(&timeline, 1_000 * ms)
        #expect(next(&timeline, 31_000 * ms) == 1_100 * ms)
        #expect(next(&timeline, 31_016 * ms) == 1_116 * ms)
    }

    @Test func gapAtTheLimitIsKept() {
        var timeline = PresentationTimeline()
        _ = next(&timeline, 0)
        #expect(next(&timeline, 100 * ms) == 100 * ms)
    }

    @Test func neverGoesBackwards() {
        var timeline = PresentationTimeline()
        _ = next(&timeline, 1_000 * ms)
        let repeated = next(&timeline, 1_000 * ms)
        let earlier = next(&timeline, 900 * ms)
        #expect(repeated > 1_000 * ms)
        #expect(earlier > repeated)
    }
}
