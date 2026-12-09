import Foundation
import SidePaneKit

@MainActor
final class PerformanceHistory: ObservableObject {
    @Published private(set) var points: [PerformancePoint] = []
    private var nextID = 0

    func append(_ snapshot: TelemetrySnapshot, host: HostStreamStats?) {
        guard snapshot.decodedFrames > 0 else {
            nextID += 1
            return
        }
        let encode = host.map { PerformanceFormat.milliseconds(micros: $0.encodeP50Micros) } ?? 0
        let arrival = snapshot.network.p50.map(PerformanceFormat.milliseconds) ?? encode
        let decode = snapshot.decode.p50.map(PerformanceFormat.milliseconds) ?? 0
        let display = snapshot.display.p50.map(PerformanceFormat.milliseconds) ?? 0
        let point = PerformancePoint(
            id: nextID,
            mac: encode,
            network: max(0, arrival - encode),
            device: decode + display,
            framesPerSecond: snapshot.framesPerSecond,
            hasLoss: snapshot.newlyLostFrames > 0
        )
        nextID += 1
        var updated = points
        updated.append(point)
        if updated.count > PerformanceUIConstants.historyCapacity {
            updated.removeFirst(updated.count - PerformanceUIConstants.historyCapacity)
        }
        points = updated
    }

    func replace(with points: [PerformancePoint]) {
        self.points = points
        nextID = (points.last?.id ?? -1) + 1
    }

    func reset() {
        points = []
        nextID = 0
    }
}
