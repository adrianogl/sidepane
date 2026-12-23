import CoreGraphics
import Foundation

enum PhysicalDisplays {
    private typealias ConfigureEnabled = @convention(c) (CGDisplayConfigRef?, CGDirectDisplayID, Bool) -> CGError

    private static let configureEnabled: ConfigureEnabled? = {
        guard let handle = dlopen(VirtualDisplayConstants.skyLightPath, RTLD_NOW),
              let symbol = dlsym(handle, VirtualDisplayConstants.configureEnabledSymbol) else { return nil }
        return unsafeBitCast(symbol, to: ConfigureEnabled.self)
    }()

    static func disableAll(except target: CGDirectDisplayID) {
        let active = activeDisplays()
        guard active.contains(target) else {
            NSLog("SidePane: display %u not active, keeping other displays on", target)
            return
        }
        let others = active.filter { $0 != target }
        var disabled = storedDisabled()
        for display in others where setEnabled(false, display) {
            disabled.insert(display)
        }
        store(disabled)
    }

    static func enableDisabled() {
        let disabled = storedDisabled()
        guard !disabled.isEmpty else { return }
        let remaining = disabled.filter { !setEnabled(true, $0) }
        store(remaining)
    }

    static func isActive(_ display: CGDirectDisplayID) -> Bool {
        CGDisplayIsActive(display) != 0
    }

    static func waitUntilAwake(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while CGDisplayIsAsleep(CGMainDisplayID()) != 0 {
            guard Date() < deadline else { return false }
            Thread.sleep(forTimeInterval: VirtualDisplayConstants.modeSettlePollInterval)
        }
        return true
    }

    static func waitUntilActive(_ display: CGDirectDisplayID, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !isActive(display) {
            guard Date() < deadline else { return false }
            Thread.sleep(forTimeInterval: VirtualDisplayConstants.modeSettlePollInterval)
        }
        return true
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool, _ display: CGDirectDisplayID) -> Bool {
        guard let configureEnabled else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return false }
        guard configureEnabled(config, display, enabled) == .success else {
            CGCancelDisplayConfiguration(config)
            return false
        }
        let result = CGCompleteDisplayConfiguration(config, .forSession)
        NSLog("SidePane: display %u enabled=%d result=%d", display, enabled ? 1 : 0, result.rawValue)
        return result == .success
    }

    private static func storedDisabled() -> Set<CGDirectDisplayID> {
        let stored = UserDefaults.standard.array(forKey: VirtualDisplayConstants.disabledDisplaysDefaultsKey) as? [Int] ?? []
        return Set(stored.map { CGDirectDisplayID($0) })
    }

    private static func store(_ displays: Set<CGDirectDisplayID>) {
        UserDefaults.standard.set(displays.map { Int($0) }, forKey: VirtualDisplayConstants.disabledDisplaysDefaultsKey)
    }

    private static func activeDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return Array(displays.prefix(Int(count)))
    }
}
