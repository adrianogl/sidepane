public struct AudioFrameSlicer: Sendable {
    public let samplesPerFrame: Int
    public let sampleRate: Int
    private var pending: [Float] = []
    private var pendingTimestamp: UInt64 = 0

    public init(samplesPerFrame: Int = WireConstants.audioFrameSamples, sampleRate: Int = WireConstants.audioSampleRate) {
        self.samplesPerFrame = max(samplesPerFrame, 1)
        self.sampleRate = max(sampleRate, 1)
        pending.reserveCapacity(self.samplesPerFrame * 2)
    }

    public var pendingCount: Int { pending.count }

    public mutating func append(_ samples: some Collection<Float>, timestamp: UInt64) -> [AudioFrame] {
        guard !samples.isEmpty else { return [] }
        let pendingDuration = duration(of: pending.count)
        pendingTimestamp = timestamp >= pendingDuration ? timestamp - pendingDuration : 0
        pending.append(contentsOf: samples)
        var frames: [AudioFrame] = []
        while pending.count >= samplesPerFrame {
            frames.append(AudioFrame(samples: Array(pending[0..<samplesPerFrame]), timestamp: pendingTimestamp))
            pending.removeFirst(samplesPerFrame)
            pendingTimestamp &+= duration(of: samplesPerFrame)
        }
        return frames
    }

    public mutating func reset() {
        pending.removeAll(keepingCapacity: true)
        pendingTimestamp = 0
    }

    private func duration(of sampleCount: Int) -> UInt64 {
        UInt64(sampleCount) * AudioFrameSlicerConstants.nanosecondsPerSecond / UInt64(sampleRate)
    }
}
