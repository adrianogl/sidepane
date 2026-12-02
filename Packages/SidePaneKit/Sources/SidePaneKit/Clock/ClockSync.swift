public struct ClockSync: Sendable {
    private var samples: [ClockSample]
    private var count = 0
    private var next = 0
    private var bestIndex = 0

    public init() {
        samples = [ClockSample](repeating: ClockSample(rtt: 0, offset: 0), count: ClockConstants.sampleCapacity)
    }

    public var offset: Int64? {
        count == 0 ? nil : samples[bestIndex].offset
    }

    public var bestRTT: UInt64? {
        count == 0 ? nil : samples[bestIndex].rtt
    }

    @discardableResult
    public mutating func record(t0: UInt64, t1: UInt64, t2: UInt64) -> Bool {
        guard t2 >= t0 else { return false }
        let rtt = t2 - t0
        guard rtt <= ClockConstants.maxRTTNanoseconds else { return false }
        let offset = Int64(bitPattern: t1 &- (t0 &+ rtt / 2))
        samples[next] = ClockSample(rtt: rtt, offset: offset)
        next = (next + 1) % ClockConstants.sampleCapacity
        count = min(count + 1, ClockConstants.sampleCapacity)
        var best = 0
        for index in 1..<count where samples[index].rtt < samples[best].rtt {
            best = index
        }
        bestIndex = best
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
}
