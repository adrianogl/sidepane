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
    private var displayDurations = LatencyStats()
    private var sessionDecodedFrames = 0
    private var sessionBytes = 0
    private var sessionLostFrames = 0
    private var sessionDroppedFrames = 0
    private var snapshotMarkAt = DispatchTime.now().uptimeNanoseconds
    private var snapshotMarkDecodedFrames = 0
    private var snapshotMarkBytes = 0

    func recordBytes(_ count: Int) {
        receivedBytes += count
        sessionBytes += count
    }

    func recordLost() {
        lostFrames += 1
        sessionLostFrames += 1
    }

    func recordDropped() {
        droppedFrames += 1
        sessionDroppedFrames += 1
    }

    func recordKeyframeRequest() {
        keyframeRequests += 1
    }

    func record(_ timing: FrameTiming, captureInClientTime capture: UInt64?) {
        decodedFrames += 1
        sessionDecodedFrames += 1
        if timing.decodedAt >= timing.decodeStartedAt {
            decodeDurations.record(timing.decodedAt - timing.decodeStartedAt)
        }
        if timing.enqueuedAt >= timing.decodedAt {
            displayDurations.record(timing.enqueuedAt - timing.decodedAt)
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
        displayDurations = LatencyStats()
        sessionDecodedFrames = 0
        sessionBytes = 0
        sessionLostFrames = 0
        sessionDroppedFrames = 0
        snapshotMarkAt = periodStartedAt
        snapshotMarkDecodedFrames = 0
        snapshotMarkBytes = 0
    }

    func makeSnapshot() -> TelemetrySnapshot {
        let now = DispatchTime.now().uptimeNanoseconds
        let seconds = max(Double(now - snapshotMarkAt) / 1e9, .leastNonzeroMagnitude)
        let snapshot = TelemetrySnapshot(
            framesPerSecond: Double(sessionDecodedFrames - snapshotMarkDecodedFrames) / seconds,
            megabitsPerSecond: Double(sessionBytes - snapshotMarkBytes) * 8 / seconds / 1e6,
            decodedFrames: sessionDecodedFrames,
            lostFrames: sessionLostFrames,
            droppedFrames: sessionDroppedFrames,
            network: StageLatency(p50: networkLatencies.p50, p95: networkLatencies.p95),
            decode: StageLatency(p50: decodeDurations.p50, p95: decodeDurations.p95),
            display: StageLatency(p50: displayDurations.p50, p95: displayDurations.p95),
            total: StageLatency(p50: endToEndLatencies.p50, p95: endToEndLatencies.p95)
        )
        snapshotMarkAt = now
        snapshotMarkDecodedFrames = sessionDecodedFrames
        snapshotMarkBytes = sessionBytes
        return snapshot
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
