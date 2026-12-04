import Foundation

public enum SecurityConstants {
    public static let keyByteCount = 32
    public static let sessionNonceByteCount = 32
    public static let pairingCodeDigits = 6
    public static let pairingCodeModulus: UInt32 = 1_000_000
    public static let replayWindowSize: UInt64 = 64
    public static let counterByteCount = 8
    public static let tagByteCount = 16
    public static let noncePrefix = Data(repeating: 0, count: 4)
    public static let pairingSalt = Data("sidepane-pair-v1".utf8)
    public static let pairingCodeLabel = Data("sidepane-code-v2".utf8)
    public static let pairingCommitmentLabel = Data("sidepane-commit-v1".utf8)
    public static let pairingNonceByteCount = 32
    public static let sessionLabel = Data("sidepane-session-v1".utf8)
    public static let hostToClientControlLabel = Data("control-h2c".utf8)
    public static let clientToHostControlLabel = Data("control-c2h".utf8)
    public static let hostToClientVideoLabel = Data("video-h2c".utf8)
    public static let clientToHostVideoLabel = Data("video-c2h".utf8)
    public static let hostToClientAudioLabel = Data("audio-h2c".utf8)
    public static let clientToHostAudioLabel = Data("audio-c2h".utf8)
}
