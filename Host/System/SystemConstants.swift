import Foundation
import SidePaneKit

enum SystemConstants {
    static let sharingDomain = "com.apple.sharingd"
    static let airDropModeKey = "DiscoverableMode"
    static let airDropOffMode = "Off"
    static let universalControlDomain = "com.apple.universalcontrol"
    static let universalControlDisableKey = "Disable"
    static let settingsURLs: [MacSettingsPane: String] = [
        .airDrop: "x-apple.systempreferences:com.apple.AirDrop-Handoff-Settings.extension",
        .displays: "x-apple.systempreferences:com.apple.Displays-Settings.extension",
    ]
    static let memoryPressureSysctl = "kern.memorystatus_vm_pressure_level"
    static let memoryPressureWarningLevel: Int32 = 2
    static let memoryPressureCriticalLevel: Int32 = 4
    static let appUsageQueueLabel = "dev.aglv.sidepane.app-usage"
    static let appUsageSampleInterval = DispatchTimeInterval.seconds(1)
    static let appUsageSampleSeconds = 1.0
    static let appIconSides = [64, 48, 32]
    static let mediaUsageQueueLabel = "dev.aglv.sidepane.media-usage"
    static let responsiblePIDSymbol = "responsibility_get_pid_responsible_for_pid"
    static let excludedAppBundleIDs: Set<String> = ["com.apple.finder"]
}
