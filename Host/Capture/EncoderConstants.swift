import CoreMedia
import VideoToolbox

enum EncoderConstants {
    static let frameRate: Int32 = 60
    static let lanBitRate = 40_000_000
    static let tailscaleBitRate = 12_000_000
    static let degradedFrameRate: Int32 = 30
    static let degradedBitRateDivisor = 2
    static let keyFrameIntervalFrames = 60 * 60 * 60
    static let captureQueueDepth = 5
    static let captureIntervalPercentOfFrame: Int32 = 90
    static let maxFramesInFlight = 2
    static let pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    static let annexBStartCode: [UInt8] = [0, 0, 0, 1]
    static let avccLengthSize = 4
    static let keyframeRefreshDelay = DispatchTimeInterval.milliseconds(50)
    static let keyframeRefreshAttempts = 5
    static let keyframeRefreshQueueLabel = "dev.aglv.sidepane.keyframe-refresh"
    static let presentationTimescale: CMTimeScale = 1_000_000_000
    static let displayLookupAttempts = 12
    static let displayLookupInterval = Duration.milliseconds(250)
}
