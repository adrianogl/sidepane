public enum MicOffReason: UInt8, Sendable, Equatable, CaseIterable {
    case stopped = 0
    case blackHoleMissing = 1
    case outputFailed = 2
}
