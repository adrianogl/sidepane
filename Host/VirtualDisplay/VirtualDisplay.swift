import CoreGraphics
import Foundation
import SidePaneKit

enum VirtualDisplayError: Error {
    case creationFailed
    case settingsRejected
    case modeNotApplied
}

final class VirtualDisplay {
    let panel: ClientDisplay
    private(set) var mode: ClientDisplay
    private let display: CGVirtualDisplay

    var displayID: CGDirectDisplayID { display.displayID }

    var currentMode: ClientDisplay {
        let scale = Int(panel.scale)
        if let systemMode = CGDisplayCopyDisplayMode(displayID), systemMode.pixelWidth > 0, systemMode.pixelHeight > 0,
           let width = UInt16(exactly: systemMode.pixelWidth), let height = UInt16(exactly: systemMode.pixelHeight) {
            return ClientDisplay(pixelWidth: width, pixelHeight: height, scale: panel.scale)
        }
        let bounds = CGDisplayBounds(displayID)
        return panel.oriented(DisplayOrientation(width: bounds.width * Double(scale), height: bounds.height * Double(scale)))
    }

    init(panel: ClientDisplay, orientation: DisplayOrientation, serialNumber: UInt32 = VirtualDisplay.nextSerialNumber()) throws {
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
        let mode = panel.oriented(orientation)
        guard display.apply(Self.settings(for: mode)) else { throw VirtualDisplayError.settingsRejected }
        self.panel = panel
        self.mode = mode
        self.display = display
    }

    func apply(orientation: DisplayOrientation) throws {
        let target = panel.oriented(orientation)
        guard currentMode != target else {
            mode = target
            return
        }
        guard display.apply(Self.settings(for: target)) else { throw VirtualDisplayError.settingsRejected }
        try waitUntilApplied(target)
        mode = target
    }

    private func waitUntilApplied(_ target: ClientDisplay) throws {
        let deadline = Date().addingTimeInterval(VirtualDisplayConstants.modeSettleTimeout)
        while currentMode != target {
            guard Date() < deadline else { throw VirtualDisplayError.modeNotApplied }
            Thread.sleep(forTimeInterval: VirtualDisplayConstants.modeSettlePollInterval)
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
                width: UInt32(mode.pixelWidth) / UInt32(mode.scale),
                height: UInt32(mode.pixelHeight) / UInt32(mode.scale),
                refreshRate: VirtualDisplayConstants.refreshRate
            )
        ]
        return settings
    }
}
