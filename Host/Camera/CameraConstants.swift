import CoreGraphics
import CoreVideo
import Foundation

enum CameraConstants {
    static let windowTitlePrefix = "Câmera do "
    static let windowDefaultSize = CGSize(width: 640, height: 360)
    static let windowAspectRatio = CGSize(width: 16, height: 9)
    static let windowAutosaveName = "SidePaneCameraWindow"
    static let stashVisibleWidth: CGFloat = 28
    static let stashEdgeMargin: CGFloat = 16
    static let stashOverflowFraction: CGFloat = 0.3
    static let stashMousePollInterval: TimeInterval = 0.05
    static let receiverQueueLabel = "dev.aglv.sidepane.camera"
    static let expiryInterval: DispatchTimeInterval = .milliseconds(5)
    static let expiryLeeway: DispatchTimeInterval = .milliseconds(1)
    static let lossKeyframeRequestInterval: UInt64 = 250_000_000
    static let waitingKeyframeRequestInterval: UInt64 = 1_000_000_000
    static let nalLengthSize = 4
    static let hevcTypeShift: UInt8 = 1
    static let hevcTypeMask: UInt8 = 0x3F
    static let hevcParameterSetTypes: ClosedRange<UInt8> = 32...34
    static let nanosecondsPerSecond: Int32 = 1_000_000_000
    static let outputBufferAttributes = [
        kCVPixelBufferIOSurfacePropertiesKey: [CFString: Any]() as CFDictionary
    ] as CFDictionary
}
