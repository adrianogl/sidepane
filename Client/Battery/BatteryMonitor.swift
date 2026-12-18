import UIKit

@MainActor
final class BatteryMonitor: ObservableObject {
    @Published private(set) var reading: BatteryReading?
    var onChange: ((BatteryReading) -> Void)?
    private var observers: [NSObjectProtocol] = []

    func start() {
        guard observers.isEmpty else { return }
        UIDevice.current.isBatteryMonitoringEnabled = true
        let names = [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        refresh()
    }

    private func refresh() {
        let device = UIDevice.current
        let next: BatteryReading? = switch device.batteryState {
        case .unknown:
            nil
        case .unplugged, .charging, .full:
            device.batteryLevel < 0 ? nil : BatteryReading(
                percent: Int((device.batteryLevel * 100).rounded()),
                isOnPower: device.batteryState != .unplugged
            )
        @unknown default:
            nil
        }
        guard next != reading else { return }
        reading = next
        if let next { onChange?(next) }
    }
}
