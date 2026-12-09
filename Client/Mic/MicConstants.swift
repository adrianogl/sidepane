import AVFoundation

enum MicConstants {
    static let bitRate = 48_000
    static let queueLabel = "dev.aglv.sidepane.mic"
    static let senderQueueLabel = "dev.aglv.sidepane.mic.sender"
    static let drainInterval: DispatchTimeInterval = .milliseconds(5)
    static let drainLeeway: DispatchTimeInterval = .microseconds(500)
    static let statsInterval: DispatchTimeInterval = .seconds(5)
    static let statsIntervalSeconds = 5.0
    static let captureBufferCapacity = 96_000
    static let resampleHeadroomFrames = 64
    static let nanosecondsPerSecond = 1_000_000_000.0
    static let samplesPerMillisecond = 48.0
    static let bitsPerByte = 8.0
    static let bitsPerKilobit = 1_000.0
    static let levelPublishInterval: UInt64 = 50_000_000
    static let preferredInputKey = "micPreferredInput"
    static let bluetoothInputTypes: Set<AVAudioSession.Port> = [.bluetoothHFP, .bluetoothLE]
}
