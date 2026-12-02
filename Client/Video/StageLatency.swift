struct StageLatency: Equatable {
    var p50: UInt64?
    var p95: UInt64?

    static let empty = StageLatency(p50: nil, p95: nil)
}
