import CoreGraphics
import Foundation
import SidePaneKit

enum VirtualDisplayError: Error {
    case creationFailed
    case settingsRejected
    case modeNotApplied
    case modeUnsupported
}

final class VirtualDisplay {
    let panel: DisplayPanel
    let modes: [ClientDisplay]
    private(set) var mode: ClientDisplay
    private let display: CGVirtualDisplay

    var displayID: CGDirectDisplayID { display.displayID }

    var currentMode: ClientDisplay {
        modes.first { isShowing($0) } ?? mode
    }

    init(mode: ClientDisplay, serialNumber: UInt32 = VirtualDisplay.nextSerialNumber()) throws {
        let panel = DisplayPanel(mode)
        let side = UInt32(max(panel.pixelWidth, panel.pixelHeight))
        let descriptor = CGVirtualDisplayDescriptor()
        descriptor.queue = DispatchQueue(label: "dev.aglv.sidepane.virtual-display")
        descriptor.name = VirtualDisplayConstants.name
        descriptor.maxPixelsWide = side
        descriptor.maxPixelsHigh = side
        descriptor.sizeInMillimeters = CGSize(
            width: Double(panel.pixelWidth) / VirtualDisplayConstants.pixelsPerInch * VirtualDisplayConstants.millimetersPerInch,
            height: Double(panel.pixelHeight) / VirtualDisplayConstants.pixelsPerInch * VirtualDisplayConstants.millimetersPerInch
        )
        descriptor.vendorID = VirtualDisplayConstants.vendorID
        descriptor.productID = VirtualDisplayConstants.productID
        descriptor.serialNum = serialNumber
        descriptor.terminationHandler = { _, _ in }

        guard let display = CGVirtualDisplay(descriptor: descriptor) else { throw VirtualDisplayError.creationFailed }
        guard display.apply(Self.settings(for: mode)) else { throw VirtualDisplayError.settingsRejected }
        self.panel = panel
        self.modes = panel.modes(including: mode)
        self.mode = mode
        self.display = display
    }

    func supports(_ target: ClientDisplay) -> Bool {
        modes.contains(target) || isTopOfPanel(target)
    }

    func isTopOfPanel(_ target: ClientDisplay) -> Bool {
        guard target.isValid else { return false }
        return modes.contains { full in
            full.scale == target.scale && full.pixelWidth == target.pixelWidth && target.pixelHeight < full.pixelHeight
        }
    }

    func apply(_ target: ClientDisplay) throws {
        guard supports(target) else { throw VirtualDisplayError.modeUnsupported }
        guard !isShowing(target) else {
            mode = target
            return
        }
        guard display.apply(Self.settings(for: target)) else { throw VirtualDisplayError.settingsRejected }
        try waitUntilApplied(target)
        mode = target
    }

    func isShowing(_ target: ClientDisplay) -> Bool {
        if let systemMode = CGDisplayCopyDisplayMode(displayID), systemMode.pixelWidth > 0, systemMode.pixelHeight > 0 {
            return systemMode.width == Int(target.pointWidth)
                && systemMode.height == Int(target.pointHeight)
                && systemMode.pixelWidth == Int(target.streamWidth)
                && systemMode.pixelHeight == Int(target.streamHeight)
        }
        let bounds = CGDisplayBounds(displayID)
        return Int(bounds.width) == Int(target.pointWidth) && Int(bounds.height) == Int(target.pointHeight)
    }

    private func waitUntilApplied(_ target: ClientDisplay) throws {
        let deadline = Date().addingTimeInterval(VirtualDisplayConstants.modeSettleTimeout)
        while !isShowing(target) {
            guard Date() < deadline else { throw VirtualDisplayError.modeNotApplied }
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(VirtualDisplayConstants.modeSettlePollInterval))
        }
    }

    static func nextSerialNumber() -> UInt32 {
        let defaults = UserDefaults.standard
        let stored = UInt32(truncatingIfNeeded: defaults.integer(forKey: VirtualDisplayConstants.serialNumberDefaultsKey))
        let serial = max(stored &+ 1, VirtualDisplayConstants.firstSerialNumber)
        defaults.set(Int(serial), forKey: VirtualDisplayConstants.serialNumberDefaultsKey)
        return serial
    }

    private static func settings(for mode: ClientDisplay) -> CGVirtualDisplaySettings {
        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = mode.scale > 1 ? 1 : 0
        settings.modes = [
            CGVirtualDisplayMode(
                width: UInt32(mode.pointWidth),
                height: UInt32(mode.pointHeight),
                refreshRate: VirtualDisplayConstants.refreshRate
            )
        ]
        return settings
    }
}
