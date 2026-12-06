public struct QualityLadder: Sendable, Equatable {
    public private(set) var level = 0
    public private(set) var recoveryHoldNanoseconds = ProfileConstants.qualityRecoveryBaseNanoseconds
    private var changedAt: UInt64 = 0
    private var lastRecoveryAt: UInt64?

    public init() {}

    public var bitRateFactor: Double {
        ProfileConstants.qualityBitRateFactors[level]
    }

    public var isLowest: Bool {
        level == maxLevel
    }

    private var maxLevel: Int {
        ProfileConstants.qualityBitRateFactors.count - 1
    }

    @discardableResult
    public mutating func update(isStressed: Bool, isWorsening: Bool, now: UInt64) -> Bool {
        let held = now &- changedAt
        if isStressed {
            guard level < maxLevel, level == 0 || (isWorsening && held >= ProfileConstants.qualityStepDownNanoseconds) else { return false }
            if level == 0 {
                let recoveredRecently = lastRecoveryAt.map { now &- $0 < recoveryHoldNanoseconds * 2 } ?? false
                recoveryHoldNanoseconds = recoveredRecently
                    ? min(recoveryHoldNanoseconds * 2, ProfileConstants.qualityRecoveryMaxNanoseconds)
                    : ProfileConstants.qualityRecoveryBaseNanoseconds
            }
            level += 1
            changedAt = now
            return true
        }
        guard level > 0, held >= recoveryHoldNanoseconds else { return false }
        level -= 1
        changedAt = now
        if level == 0 {
            lastRecoveryAt = now
        }
        return true
    }
}
