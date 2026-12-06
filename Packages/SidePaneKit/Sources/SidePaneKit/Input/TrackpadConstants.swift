enum TrackpadConstants {
    static let slopPoints = 4.0
    static let twoFingerSlopPoints = 8.0
    static let tapMaxNanoseconds: UInt64 = 250_000_000
    static let doubleTapNanoseconds: UInt64 = 300_000_000
    static let baseGain = 1.4
    static let gainPerPointPerSecond = 1.0 / 450.0
    static let maxGain = 4.5
    static let minSampleIntervalSeconds = 0.004
}
