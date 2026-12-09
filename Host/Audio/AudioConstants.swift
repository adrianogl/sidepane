import CoreAudio
import CoreMedia
import Foundation

enum AudioConstants {
    static let defaultOutputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    static let defaultInputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    static let bitRate = 128_000
    static let nanosecondsPerSecond: UInt64 = 1_000_000_000
    static let queueLabel = "dev.aglv.sidepane.audio"
    static let captureVideoSide = 2
    static let captureFrameInterval = CMTime(value: 1, timescale: 1)
    static let captureQueueDepth = 1
    static let restartDelay: Duration = .milliseconds(500)
    static let maxRestartAttempts = 5
    static let statsInterval: DispatchTimeInterval = .seconds(5)
    static let statsIntervalSeconds = 5.0
    static let silencedOutputDefaultsKey = "silencedOutput"
    static let silencedVolume: Float32 = 0
    static let mutedValue: UInt32 = 1
    static let stereoChannelElements: [AudioObjectPropertyElement] = [1, 2]
}
