public struct LossHysteresis: Sendable, Equatable {
    public private(set) var isDegraded = false
    private var stableSamples = 0

    public init() {}

    @discardableResult
    public mutating func record(lossRatio: Double) -> Bool {
        if lossRatio > ProfileConstants.degradeLossRatio {
            isDegraded = true
            stableSamples = 0
        } else if isDegraded, lossRatio <= ProfileConstants.recoverLossRatio {
            stableSamples += 1
            if stableSamples >= ProfileConstants.recoverSampleCount {
                isDegraded = false
                stableSamples = 0
            }
        } else {
            stableSamples = 0
        }
        return isDegraded
    }
}
