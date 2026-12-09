import AVFoundation
import SidePaneKit

enum AudioConstants {
    static let volumeUpUsage: UInt16 = 0x80
    static let volumeDownUsage: UInt16 = 0x81
    static let pinnedVolume: Float = 0.5
    static let volumeChangeTolerance: Float = 0.001
    static let volumeResetDelay: DispatchTimeInterval = .milliseconds(50)
    static let volumeViewAlpha: CGFloat = 0.01
    static let queueLabel = "dev.aglv.sidepane.audio"
    static let engineQueueLabel = "dev.aglv.sidepane.audio.engine"
    static let ioBufferDuration: TimeInterval = 0.005
    static let engineRetryAttempts = 5
    static let engineRetryDelay: DispatchTimeInterval = .seconds(1)
    static let decodedFrameCapacity = 960
    static let statsInterval: DispatchTimeInterval = .seconds(5)
    static let nanosecondsPerMillisecond = 1_000_000.0
    static let builtInOutputTypes: Set<AVAudioSession.Port> = [.builtInSpeaker, .builtInReceiver]
}
