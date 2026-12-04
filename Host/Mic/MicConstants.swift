import Foundation

enum MicConstants {
    static let blackHoleUID = "BlackHole2ch_UID"
    static let blackHoleInstallCommand = "brew install blackhole-2ch"
    static let targetDepthFrames = 3
    static let minimumDepthFrames = 2
    static let maximumDepthFrames = 8
    static let catchUpMarginFrames = 1
    static let catchUpAfterFrames = 20
    static let relaxAfterFrames = 300
    static let outputChannelCount = 2
    static let outputBufferFrames: UInt32 = 240
    static let receiverQueueLabel = "dev.aglv.sidepane.mic.receiver"
    static let playerQueueLabel = "dev.aglv.sidepane.mic.player"
    static let toneQueueLabel = "dev.aglv.sidepane.mic.tone"
    static let statsInterval: DispatchTimeInterval = .seconds(5)
    static let latencyWindowCapacity = 1_000
    static let frameDurationMilliseconds = 10.0
    static let nanosecondsPerMillisecond = 1_000_000.0
    static let millisecondsPerSecond = 1_000.0
    static let toneTestArgument = "micToneTest"
    static let toneFrequency = 440.0
    static let toneAmplitude: Float = 0.2
    static let toneInterval: DispatchTimeInterval = .milliseconds(10)
}
