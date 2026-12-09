import Foundation
import SidePaneKit

enum AppUsageSort: CaseIterable {
    case cpu
    case memory
    case name

    var title: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "Memória"
        case .name: "Nome"
        }
    }

    func value(of app: AppUsage) -> Double {
        switch self {
        case .cpu, .name: Double(app.cpuPercent)
        case .memory: Double(app.memoryBytes)
        }
    }

    func sorted(_ apps: [AppUsage]) -> [AppUsage] {
        switch self {
        case .name: apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .cpu, .memory: apps.sorted { value(of: $0) > value(of: $1) }
        }
    }
}
