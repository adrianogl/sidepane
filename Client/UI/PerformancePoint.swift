import SidePaneKit

struct PerformancePoint: Identifiable, Equatable {
    let id: Int
    let mac: Double
    let network: Double
    let device: Double
    let framesPerSecond: Double
    let hasLoss: Bool

    var total: Double { mac + network + device }

    func value(of stage: PerformanceStage) -> Double {
        switch stage {
        case .mac: mac
        case .network: network
        case .device: device
        }
    }
}
