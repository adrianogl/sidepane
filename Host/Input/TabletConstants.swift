import CoreGraphics
import Foundation

enum TabletConstants {
    static let vendorID: Int64 = 0x05AC
    static let tabletID: Int64 = 1
    static let pointerID: Int64 = 1
    static let deviceID: Int64 = 0x5350
    static let systemTabletID: Int64 = 0
    static let vendorPointerType: Int64 = 0x0802
    static let vendorPointerSerialNumber: Int64 = 1
    static let vendorUniqueID: Int64 = 0x5350
    static let capabilityMask: Int64 = 0x25C7
    static let penPointerType: Int64 = 1
    static let tipButtonMask: Int64 = 1
    static let probeDelaySeconds = 3.0
    static let probeDurationSeconds = 2.0
    static let probeSamplesPerSecond = 240.0
    static let probeExitDelaySeconds = 0.5
    static let probeWidthFraction = 0.3
    static let probeHeightFraction = 0.5
    static let probeTiltMagnitude = 0.7
    static let degreesPerTurn = 360.0
}
