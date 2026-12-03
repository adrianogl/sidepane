public struct ProbeReport: Sendable, Equatable {
    public let phaseIndex: UInt8
    public let received: Int
    public let expected: Int
    public let reordered: Int

    public var lossPercent: Double {
        expected == 0 ? 0 : Double(expected - received) * 100 / Double(expected)
    }
}
