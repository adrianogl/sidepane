public struct LossHysteresis: Sendable, Equatable {
    public private(set) var isDegraded = false
    private var stableSamples = 0
    private var pendingReceived = 0
    private var pendingLost = 0

    public init() {}

    @discardableResult
    public mutating func record(received: UInt32, lost: UInt32) -> Bool {
        pendingReceived += Int(received)
        pendingLost += Int(lost)
        let total = pendingReceived + pendingLost
        guard total >= ProfileConstants.minLossSampleFrames else { return isDegraded }
        let ratio = Double(pendingLost) / Double(total)
        pendingReceived = 0
        pendingLost = 0
        return record(lossRatio: ratio)
    }

    @discardableResult
    mutating func record(lossRatio: Double) -> Bool {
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
