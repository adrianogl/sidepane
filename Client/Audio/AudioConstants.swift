import SidePaneKit
import Foundation

enum AudioConstants {
    static let silentFrame = [Float](repeating: 0, count: WireConstants.audioFrameSamples * WireConstants.audioChannelCount)
    static let queueLabel = "dev.aglv.sidepane.audio"
    static let targetDepthFrames = 4
    static let minimumDepthFrames = 2
    static let maximumDepthFrames = 10
    static let catchUpMarginFrames = 3
    static let catchUpAfterFrames = 100
    static let relaxAfterFrames = 500
    static let maxConcealedFrames = 5
    static let resyncDistanceFrames: UInt32 = 50
    static let ioBufferDuration: TimeInterval = 0.005
    static let decodedFrameCapacity = 960
    static let statsInterval: DispatchTimeInterval = .seconds(5)
    static let nanosecondsPerMillisecond = 1_000_000.0
}
