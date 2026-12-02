import CoreGraphics
import Foundation

enum VirtualDisplayError: Error {
    case creationFailed
    case settingsRejected
}

final class VirtualDisplay {
    private let display: CGVirtualDisplay

    var displayID: CGDirectDisplayID { display.displayID }

    init(serialNumber: UInt32 = VirtualDisplayConstants.serialNumber) throws {
        let descriptor = CGVirtualDisplayDescriptor()
        descriptor.queue = DispatchQueue(label: "dev.aglv.sidepane.virtual-display")
        descriptor.name = VirtualDisplayConstants.name
        descriptor.maxPixelsWide = VirtualDisplayConstants.pixelWidth
        descriptor.maxPixelsHigh = VirtualDisplayConstants.pixelHeight
        descriptor.sizeInMillimeters = VirtualDisplayConstants.sizeInMillimeters
        descriptor.vendorID = VirtualDisplayConstants.vendorID
        descriptor.productID = VirtualDisplayConstants.productID
        descriptor.serialNum = serialNumber
        descriptor.terminationHandler = { _, _ in }

        guard let display = CGVirtualDisplay(descriptor: descriptor) else { throw VirtualDisplayError.creationFailed }

        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = 1
        settings.modes = [
            CGVirtualDisplayMode(
                width: VirtualDisplayConstants.pointWidth,
                height: VirtualDisplayConstants.pointHeight,
                refreshRate: VirtualDisplayConstants.refreshRate
            )
        ]
        guard display.apply(settings) else { throw VirtualDisplayError.settingsRejected }
        self.display = display
    }
}
