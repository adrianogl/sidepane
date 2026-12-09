import CoreMedia
import CoreVideo
import Foundation

enum CameraConstants {
    static let previewAttachQueueLabel = "dev.aglv.sidepane.camera.preview"
    static let width: Int32 = 1920
    static let height: Int32 = 1080
    static let landscapeAspectWidth = 16
    static let landscapeAspectHeight = 9
    static let frameRate: Int32 = 30
    static let bitRate = 8_000_000
    static let keyFrameIntervalFrames = 30 * 60
    static let maxFramesInFlight = 2
    static let nalLengthSize = 4
    static let pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    static let captureQueueLabel = "dev.aglv.sidepane.camera.capture"
    static let senderQueueLabel = "dev.aglv.sidepane.camera.sender"
    static let nanosecondsPerSecond = 1_000_000_000.0
    static let noticeDuration: Duration = .seconds(5)
    static let lensKey = "cameraLens"
}
