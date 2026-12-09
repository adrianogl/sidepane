import Foundation
import SidePaneKit

@MainActor
final class PerformanceModel: ObservableObject {
    @Published private(set) var diagnosis = PerformanceDiagnosis.idle
    @Published private(set) var alert: PerformanceAlert?
    private(set) var hostStats: HostStreamStats?
    let history = PerformanceHistory()
    private var tracker = PerformanceAlertTracker()

    func updateHost(_ stats: HostStreamStats) {
        hostStats = stats
    }

    func update(_ snapshot: TelemetrySnapshot) {
        let next = PerformanceDiagnosis(PerformanceSample(
            host: hostStats,
            hasVideo: snapshot.decodedFrames > 0,
            lossPercent: snapshot.lossPercent,
            decodeP95Milliseconds: snapshot.decode.p95.map(PerformanceFormat.milliseconds),
            displayP95Milliseconds: snapshot.display.p95.map(PerformanceFormat.milliseconds),
            droppedFramesPerSecond: snapshot.droppedFramesPerSecond
        ))
        if next != diagnosis { diagnosis = next }
        history.append(snapshot, host: hostStats)
        let nextAlert = tracker.record(next, at: DispatchTime.now().uptimeNanoseconds)
        if nextAlert != alert { alert = nextAlert }
    }

    func reset() {
        hostStats = nil
        history.reset()
        tracker = PerformanceAlertTracker()
        diagnosis = .idle
        alert = nil
    }
}
