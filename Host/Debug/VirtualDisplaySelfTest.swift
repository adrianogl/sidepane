import CoreGraphics
import Foundation

enum VirtualDisplaySelfTest {
    static func onlineDisplays() -> [String] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).map { "\($0):v\(CGDisplayVendorNumber($0)):s\(CGDisplaySerialNumber($0))" }
    }

    static func run(output: URL) {
        var lines = ["start \(onlineDisplays())"]
        let serial = UInt32(UserDefaults.standard.integer(forKey: "selfTestSerial"))
        var display = try? VirtualDisplay(panel: VirtualDisplayConstants.defaultDisplay, orientation: .landscape, serialNumber: serial == 0 ? VirtualDisplay.nextSerialNumber() : serial)
        lines.append("created id=\(display?.displayID ?? 0) \(onlineDisplays())")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            display = nil
            lines.append("released \(onlineDisplays())")
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                lines.append("after3s \(onlineDisplays())")
                try? lines.joined(separator: "\n").write(to: output, atomically: true, encoding: .utf8)
                exit(0)
            }
        }
    }
}
