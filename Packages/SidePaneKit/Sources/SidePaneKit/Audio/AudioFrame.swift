public struct AudioFrame: Equatable, Sendable {
    public let samples: [Float]
    public let timestamp: UInt64

    public init(samples: [Float], timestamp: UInt64) {
        self.samples = samples
        self.timestamp = timestamp
    }
}
