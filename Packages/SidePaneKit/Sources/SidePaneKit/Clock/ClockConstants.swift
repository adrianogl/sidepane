enum ClockConstants {
    static let sampleCapacity = 8
    static let refreshIntervalNanoseconds: UInt64 = 5_000_000_000
    static let maxRTTNanoseconds: UInt64 = 500_000_000
    static let latencyWindowCapacity = 600
}
