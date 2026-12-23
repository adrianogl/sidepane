import CoreGraphics
import Foundation
import SidePaneKit

enum VirtualDisplayConstants {
    static let name = "SidePane"
    static let defaultDisplay = ClientDisplay(pixelWidth: 2732, pixelHeight: 2048, scale: 2)
    static let phonePanel = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
    static let hiDPIScale: UInt8 = 2
    static let panelScales: [UInt8] = [2, 3]
    static let phoneSelfTestArgument = "selfTestPhone"
    static let rotateSelfTestArgument = "selfTestRotate"
    static let phoneSelfTestSwitches = 20
    static let phoneSelfTestPause: TimeInterval = 0.5
    static let refreshRate: Double = 60
    static let pixelsPerInch: Double = 264
    static let millimetersPerInch: Double = 25.4
    static let vendorID: UInt32 = 0x5350
    static let productID: UInt32 = 0x0001
    static let serialNumbers: ClosedRange<UInt32> = 1...8
    static let modeSettleTimeout: TimeInterval = 4
    static let modeSettlePollInterval: TimeInterval = 0.01
    static let activationTimeout: TimeInterval = 1
    static let wakeTimeout: TimeInterval = 2
    static let lastDisplayModeDefaultsKey = "lastDisplayMode"
    static let disabledDisplaysDefaultsKey = "disabledPhysicalDisplays"
    static let skyLightPath = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
    static let displayWakeReason = "SidePane mostra a tela no iPad ou no iPhone"
    static let configureEnabledSymbol = "SLSConfigureDisplayEnabled"
}
