public struct ClockSync: Sendable {
    private var samples: [ClockSample]
    private var count = 0
    private var next = 0
    private var publishedOffset: Int64?
    private var publishedRTT: UInt64?
    private var publishedAt: UInt64 = 0

    public init() {
        samples = [ClockSample](repeating: ClockSample(rtt: 0, offset: 0), count: ClockConstants.sampleCapacity)
    }

    public var offset: Int64? { publishedOffset }

    public var bestRTT: UInt64? { publishedRTT }

    @discardableResult
    public mutating func record(t0: UInt64, t1: UInt64, t2: UInt64) -> Bool {
        guard t2 >= t0 else { return false }
        let rtt = t2 - t0
        guard rtt <= ClockConstants.maxRTTNanoseconds else { return false }
        let offset = Int64(bitPattern: t1 &- (t0 &+ rtt / 2))
        samples[next] = ClockSample(rtt: rtt, offset: offset)
        next = (next + 1) % ClockConstants.sampleCapacity
        count = min(count + 1, ClockConstants.sampleCapacity)
        if publishedOffset == nil || t2 &- publishedAt >= ClockConstants.refreshIntervalNanoseconds {
            publish(at: t2)
        }
        return true
    }

    public func hostToClient(_ hostTime: UInt64) -> UInt64? {
        guard let offset else { return nil }
        if offset >= 0 {
            let result = hostTime.subtractingReportingOverflow(UInt64(offset))
            return result.overflow ? nil : result.partialValue
        }
        let result = hostTime.addingReportingOverflow(offset.magnitude)
        return result.overflow ? nil : result.partialValue
    }

    public func clientToHost(_ clientTime: UInt64) -> UInt64? {
        guard let offset else { return nil }
        if offset >= 0 {
            let result = clientTime.addingReportingOverflow(UInt64(offset))
            return result.overflow ? nil : result.partialValue
        }
        let result = clientTime.subtractingReportingOverflow(offset.magnitude)
        return result.overflow ? nil : result.partialValue
    }

    private mutating func publish(at time: UInt64) {
        guard let best = samples[0..<count].min(by: { $0.rtt < $1.rtt }) else { return }
        publishedOffset = best.offset
        publishedRTT = best.rtt
        publishedAt = time
    }
}
