import CoreGraphics
import CoreVideo
import Foundation

enum CameraConstants {
    static let windowTitle = "Câmera do iPad"
    static let windowPixelSize = CGSize(width: 1920, height: 1080)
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
