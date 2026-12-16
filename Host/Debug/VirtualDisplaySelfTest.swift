import CoreGraphics
import Foundation
import SidePaneKit

enum VirtualDisplaySelfTest {
    static func onlineDisplays() -> [String] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        return ids.prefix(Int(count)).map { "\($0):v\(CGDisplayVendorNumber($0)):s\(CGDisplaySerialNumber($0))" }
    }

    static func run(output: URL) {
        guard !UserDefaults.standard.bool(forKey: VirtualDisplayConstants.phoneSelfTestArgument) else {
            runPhone(output: output)
            return
        }
        guard !UserDefaults.standard.bool(forKey: VirtualDisplayConstants.rotateSelfTestArgument) else {
            runRotate(output: output)
            return
        }
        var lines = ["start \(onlineDisplays())"]
        let serial = UInt32(UserDefaults.standard.integer(forKey: "selfTestSerial"))
        var display = try? (serial == 0 ? VirtualDisplay.make(mode: VirtualDisplayConstants.defaultDisplay) : VirtualDisplay(mode: VirtualDisplayConstants.defaultDisplay, serialNumber: serial))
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

    private static func runPhone(output: URL) {
        let standard = VirtualDisplayConstants.phonePanel
        let moreSpace = ClientDisplay(pixelWidth: standard.pixelWidth, pixelHeight: standard.pixelHeight, scale: VirtualDisplayConstants.hiDPIScale)
        var lines = ["start \(onlineDisplays())"]
        var display: VirtualDisplay?
        do {
            display = try VirtualDisplay.make(mode: standard)
        } catch {
            lines.append("create failed error=\(error)")
        }
        if let display {
            lines.append("created id=\(display.displayID) modes=\(display.modes.map(describe)) \(describe(display.displayID)) online=\(onlineDisplays().count)")
        }
        var targets = (0..<VirtualDisplayConstants.phoneSelfTestSwitches).map { $0.isMultiple(of: 2) ? moreSpace : standard }
        func step() {
            guard let display, !targets.isEmpty else {
                display.map { lines.append("final id=\($0.displayID) \(describe($0.displayID))") }
                display = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + VirtualDisplayConstants.phoneSelfTestPause) {
                    lines.append("released online=\(onlineDisplays().count) \(onlineDisplays())")
                    try? lines.joined(separator: "\n").write(to: output, atomically: true, encoding: .utf8)
                    exit(0)
                }
                return
            }
            let target = targets.removeFirst()
            let started = DispatchTime.now().uptimeNanoseconds
            var failure = "none"
            do {
                try display.apply(target)
            } catch {
                failure = "\(error)"
            }
            let elapsed = (DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
            lines.append("switch to \(describe(target)) id=\(display.displayID) \(describe(display.displayID)) ms=\(elapsed) online=\(onlineDisplays().count) error=\(failure)")
            DispatchQueue.main.asyncAfter(deadline: .now() + VirtualDisplayConstants.phoneSelfTestPause) { step() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + VirtualDisplayConstants.phoneSelfTestPause) { step() }
    }

    private static func runRotate(output: URL) {
        let landscape = ClientDisplay(pixelWidth: 3180, pixelHeight: 2384, scale: 2)
        let portrait = landscape.oriented(.portrait)
        var lines = ["start \(onlineDisplays())"]
        guard let display = try? VirtualDisplay.make(mode: landscape) else {
            try? "create failed".write(to: output, atomically: true, encoding: .utf8)
            exit(1)
        }
        func attempt(_ label: String, _ target: ClientDisplay) {
            let started = DispatchTime.now().uptimeNanoseconds
            var failure = "none"
            do {
                try display.apply(target)
            } catch {
                failure = "\(error)"
            }
            let elapsed = (DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
            lines.append("\(label) to \(describe(target)) \(describe(display.displayID)) ms=\(elapsed) error=\(failure)")
        }
        let steps: [(TimeInterval, () -> Void)] = [
            (2, { attempt("enabled", portrait) }),
            (2, { attempt("enabled", landscape) }),
            (2, { PhysicalDisplays.disableAll(except: display.displayID); lines.append("disabled others") }),
            (3, { attempt("single", portrait) }),
            (3, { lines.append("after3s \(describe(display.displayID))") }),
            (1, { attempt("single", landscape) }),
            (3, { lines.append("after3s \(describe(display.displayID))") }),
            (1, { attempt("keyboard", landscape.keepingTop(fraction: 636.0 / 1192.0)) }),
            (1, { attempt("keyboard closed", landscape) }),
            (1, { PhysicalDisplays.enableDisabled(); lines.append("enabled others") }),
            (3, {
                lines.append("final \(describe(display.displayID))")
                try? lines.joined(separator: "\n").write(to: output, atomically: true, encoding: .utf8)
                exit(0)
            }),
        ]
        var remaining = steps
        func next() {
            guard !remaining.isEmpty else { return }
            let (delay, action) = remaining.removeFirst()
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                action()
                next()
            }
        }
        next()
    }

    private static func describe(_ mode: ClientDisplay) -> String {
        "\(mode.pointWidth)x\(mode.pointHeight)@\(mode.scale)"
    }

    private static func describe(_ displayID: CGDirectDisplayID) -> String {
        let bounds = CGDisplayBounds(displayID)
        let pixels = CGDisplayCopyDisplayMode(displayID).map { "\($0.pixelWidth)x\($0.pixelHeight)" } ?? "none"
        return "bounds=\(Int(bounds.width))x\(Int(bounds.height)) pixels=\(pixels)"
    }
}
