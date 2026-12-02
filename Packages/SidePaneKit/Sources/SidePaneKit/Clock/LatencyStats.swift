public struct LatencyStats: Sendable {
    private var window: [UInt64]
    private var count = 0
    private var next = 0

    public init() {
        self.init(capacity: ClockConstants.latencyWindowCapacity)
    }

    public init(capacity: Int) {
        window = [UInt64](repeating: 0, count: max(capacity, 1))
    }

    public var sampleCount: Int { count }

    public mutating func record(_ nanoseconds: UInt64) {
        window[next] = nanoseconds
        next += 1
        if next == window.count { next = 0 }
        if count < window.count { count += 1 }
    }

    public var p50: UInt64? { percentile(0.5) }
    public var p95: UInt64? { percentile(0.95) }

    public func percentile(_ fraction: Double) -> UInt64? {
        guard count > 0 else { return nil }
        let sorted = window[0..<count].sorted()
        let rank = Int((fraction * Double(count)).rounded(.up))
        return sorted[min(max(rank - 1, 0), count - 1)]
    }
}
