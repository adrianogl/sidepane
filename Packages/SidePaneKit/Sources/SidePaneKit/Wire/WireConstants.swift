public enum WireConstants {
    public static let maxDatagramSize = 1200
    public static let sealedOverhead = 28
    public static let videoHeaderSize = 18
    public static let maxVideoPayload = maxDatagramSize - sealedOverhead - videoHeaderSize
    public static let wireVersion: UInt8 = 1
    public static let keyframeFlag: UInt8 = 0b0000_0001
    public static let frameExpiry: Duration = .milliseconds(100)
    public static let maxInFlightFrames = 64
    public static let nackRetryInterval: Duration = .milliseconds(25)
    public static let nackTailDelay: Duration = .milliseconds(8)
    public static let maxNackFragments = 512
    public static let keyframeResponseTimeoutNanoseconds: UInt64 = 500_000_000
    public static let maxFragmentsPerFrame = 2048
    public static let audioHeaderSize = 13
    public static let maxAudioPayload = maxDatagramSize - sealedOverhead - audioHeaderSize
    public static let audioSampleRate = 48_000
    public static let audioChannelCount = 2
    public static let audioFrameSamples = 480
    public static let micChannelCount = 1
}
