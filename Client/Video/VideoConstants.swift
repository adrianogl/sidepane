import CoreMedia
import CoreVideo
import Foundation
import SidePaneKit
import VideoToolbox

enum VideoConstants {
    static let queueLabel = "dev.aglv.sidepane.video"
    static let maxQueuedFrames = 30
    static let expiryInterval: DispatchTimeInterval = .milliseconds(5)
    static let telemetryInterval: DispatchTimeInterval = .seconds(2)
    static let lossReportInterval: DispatchTimeInterval = .seconds(Int(SidePaneConstants.lossReportInterval.components.seconds))
    static let snapshotInterval: DispatchTimeInterval = .milliseconds(500)
    static let lossKeyframeRequestInterval: UInt64 = 250_000_000
    static let waitingKeyframeRequestInterval: UInt64 = 1_000_000_000
    static let avccLengthSize = 4
    static let startCodeLength = 3
    static let expectedNALUnitsPerFrame = 8
    static let hevcVPSType: UInt8 = 32
    static let hevcParameterSetTypes: ClosedRange<UInt8> = 32...34
    static let h264ParameterSetTypes: ClosedRange<UInt8> = 7...8
    static let hevcTypeShift: UInt8 = 1
    static let hevcTypeMask: UInt8 = 0x3F
    static let h264TypeMask: UInt8 = 0x1F
    static let nanosecondsPerSecond: Int32 = 1_000_000_000
    static let decodeFlags: VTDecodeFrameFlags = [._EnableAsynchronousDecompression, ._1xRealTimePlayback]
    static let outputBufferAttributes = [
        kCVPixelBufferIOSurfacePropertiesKey: [CFString: Any]() as CFDictionary
    ] as CFDictionary
    static let recentLossWindowNanoseconds: UInt64 = 10_000_000_000
}
