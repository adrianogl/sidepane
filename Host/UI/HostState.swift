import CoreGraphics
import Foundation
import Observation

@Observable
final class HostState {
    var status: HostStatus = .off
    var lastError: String?
    private(set) var virtualDisplay: VirtualDisplay?

    var isDisplayOn: Bool { virtualDisplay != nil }

    private var encodeDump: EncodeDump?

    init() {
        let defaults = UserDefaults.standard
        if let dumpPath = defaults.string(forKey: "dumpPath"), let reportPath = defaults.string(forKey: "dumpReport") {
            let dump = EncodeDump(path: dumpPath)
            encodeDump = dump
            dump.run(displayID: CGDirectDisplayID(defaults.integer(forKey: "dumpDisplayID")), seconds: max(1, defaults.double(forKey: "dumpSeconds")), report: URL(fileURLWithPath: reportPath))
            return
        }
        if let path = UserDefaults.standard.string(forKey: "selfTestOutput") {
            VirtualDisplaySelfTest.run(output: URL(fileURLWithPath: path))
            return
        }
        if UserDefaults.standard.bool(forKey: "startDisplay") {
            startDisplay()
        }
    }

    func startDisplay() {
        guard virtualDisplay == nil else { return }
        do {
            virtualDisplay = try VirtualDisplay()
            status = .waiting
            lastError = nil
            NSLog("SidePane: virtual display created id=%u", virtualDisplay?.displayID ?? 0)
        } catch {
            lastError = "Não deu para criar a tela extra."
            NSLog("SidePane: virtual display failed: %@", String(describing: error))
        }
    }

    func stopDisplay() {
        virtualDisplay = nil
        status = .off
    }
}
