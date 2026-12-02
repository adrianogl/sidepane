import CoreGraphics
import Foundation
import SidePaneKit

enum VirtualDisplayError: Error {
    case creationFailed
    case settingsRejected
}

final class VirtualDisplay {
    let mode: ClientDisplay
    private let display: CGVirtualDisplay

    var displayID: CGDirectDisplayID { display.displayID }

    init(mode: ClientDisplay, serialNumber: UInt32 = VirtualDisplay.nextSerialNumber()) throws {
        let pixelWidth = UInt32(mode.pixelWidth)
        let pixelHeight = UInt32(mode.pixelHeight)
        let descriptor = CGVirtualDisplayDescriptor()
        descriptor.queue = DispatchQueue(label: "dev.aglv.sidepane.virtual-display")
        descriptor.name = VirtualDisplayConstants.name
        descriptor.maxPixelsWide = pixelWidth
        descriptor.maxPixelsHigh = pixelHeight
        descriptor.sizeInMillimeters = CGSize(
            width: Double(pixelWidth) / VirtualDisplayConstants.pixelsPerInch * VirtualDisplayConstants.millimetersPerInch,
            height: Double(pixelHeight) / VirtualDisplayConstants.pixelsPerInch * VirtualDisplayConstants.millimetersPerInch
        )
        descriptor.vendorID = VirtualDisplayConstants.vendorID
        descriptor.productID = VirtualDisplayConstants.productID
        descriptor.serialNum = serialNumber
        descriptor.terminationHandler = { _, _ in }

        guard let display = CGVirtualDisplay(descriptor: descriptor) else { throw VirtualDisplayError.creationFailed }

        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = mode.scale > 1 ? 1 : 0
        settings.modes = [
            CGVirtualDisplayMode(
                width: pixelWidth / UInt32(mode.scale),
                height: pixelHeight / UInt32(mode.scale),
                refreshRate: VirtualDisplayConstants.refreshRate
            )
        ]
        guard display.apply(settings) else { throw VirtualDisplayError.settingsRejected }
        self.mode = mode
        self.display = display
    }

    static func nextSerialNumber() -> UInt32 {
        let defaults = UserDefaults.standard
        let stored = UInt32(truncatingIfNeeded: defaults.integer(forKey: VirtualDisplayConstants.serialNumberDefaultsKey))
        let serial = max(stored &+ 1, VirtualDisplayConstants.firstSerialNumber)
        defaults.set(Int(serial), forKey: VirtualDisplayConstants.serialNumberDefaultsKey)
        return serial
    }
}
