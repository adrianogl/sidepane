import CoreGraphics
import Foundation

enum MainDisplay {
    @discardableResult
    static func make(_ target: CGDirectDisplayID) -> Bool {
        let origin = CGDisplayBounds(target).origin
        guard origin != .zero else { return true }
        let displays = activeDisplays()
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return false }
        for display in displays {
            let bounds = CGDisplayBounds(display)
            let result = CGConfigureDisplayOrigin(config, display, Int32(bounds.origin.x - origin.x), Int32(bounds.origin.y - origin.y))
            guard result == .success else {
                CGCancelDisplayConfiguration(config)
                NSLog("SidePane: main display %u rejected for %u (%d)", target, display, result.rawValue)
                return false
            }
        }
        let result = CGCompleteDisplayConfiguration(config, .forAppOnly)
        NSLog("SidePane: main display %u result=%d", target, result.rawValue)
        return result == .success
    }

    static func restore() {
        CGRestorePermanentDisplayConfiguration()
        NSLog("SidePane: display arrangement restored")
    }

    private static func activeDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [] }
        return Array(displays.prefix(Int(count)))
    }
}
