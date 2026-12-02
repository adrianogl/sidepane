import CoreMedia
import VideoToolbox

enum EncoderConstants {
    static let frameRate: Int32 = 60
    static let lanBitRate = 40_000_000
    static let keyFrameIntervalFrames = 60 * 60 * 60
    static let captureQueueDepth = 3
    static let pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    static let annexBStartCode: [UInt8] = [0, 0, 0, 1]
    static let avccLengthSize = 4
}
