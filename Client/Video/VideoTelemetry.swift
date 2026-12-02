import Foundation
import SidePaneKit

final class VideoTelemetry {
    private var periodStartedAt = DispatchTime.now().uptimeNanoseconds
    private var decodedFrames = 0
    private var receivedBytes = 0
    private var lostFrames = 0
    private var droppedFrames = 0
    private var keyframeRequests = 0
    private var decodeDurations = LatencyStats()
    private var networkLatencies = LatencyStats()
    private var endToEndLatencies = LatencyStats()

    func recordBytes(_ count: Int) {
        receivedBytes += count
    }

    func recordLost() {
        lostFrames += 1
    }

    func recordDropped() {
        droppedFrames += 1
    }

    func recordKeyframeRequest() {
        keyframeRequests += 1
    }

    func record(_ timing: FrameTiming, captureInClientTime capture: UInt64?) {
        decodedFrames += 1
        if timing.decodedAt >= timing.decodeStartedAt {
            decodeDurations.record(timing.decodedAt - timing.decodeStartedAt)
        }
        guard let capture else { return }
        if timing.receivedAt >= capture {
            networkLatencies.record(timing.receivedAt - capture)
        }
        if timing.enqueuedAt >= capture {
            endToEndLatencies.record(timing.enqueuedAt - capture)
        }
    }

    func reset() {
        periodStartedAt = DispatchTime.now().uptimeNanoseconds
        decodedFrames = 0
        receivedBytes = 0
        lostFrames = 0
        droppedFrames = 0
        keyframeRequests = 0
        decodeDurations = LatencyStats()
        networkLatencies = LatencyStats()
        endToEndLatencies = LatencyStats()
    }

    func logPeriod() {
        let now = DispatchTime.now().uptimeNanoseconds
        let seconds = max(Double(now - periodStartedAt) / 1e9, .leastNonzeroMagnitude)
        let line = String(
            format: "SidePane: fps=%.1f mbps=%.2f lost=%d dropped=%d keyframeRequests=%d decodeP50=%dus decodeP95=%dus networkP50=%dus e2eP50=%.1fms e2eP95=%.1fms",
            Double(decodedFrames) / seconds,
            Double(receivedBytes) * 8 / seconds / 1e6,
            lostFrames,
            droppedFrames,
            keyframeRequests,
            Self.microseconds(decodeDurations.p50),
            Self.microseconds(decodeDurations.p95),
            Self.microseconds(networkLatencies.p50),
            Self.milliseconds(endToEndLatencies.p50),
            Self.milliseconds(endToEndLatencies.p95)
        )
        NSLog("%@", line)
        periodStartedAt = now
        decodedFrames = 0
        receivedBytes = 0
        lostFrames = 0
        droppedFrames = 0
        keyframeRequests = 0
    }

    private static func microseconds(_ nanoseconds: UInt64?) -> Int {
        guard let nanoseconds else { return -1 }
        return Int(nanoseconds / 1_000)
    }

    private static func milliseconds(_ nanoseconds: UInt64?) -> Double {
        guard let nanoseconds else { return -1 }
        return Double(nanoseconds) / 1e6
    }
}
