public struct LossCounter: Sendable, Equatable {
    public private(set) var received: UInt32 = 0
    public private(set) var lost: UInt32 = 0
    public private(set) var hasSeenKeyframe = false

    public init() {}

    public mutating func recordReceived(isKeyframe: Bool) {
        if isKeyframe { hasSeenKeyframe = true }
        guard hasSeenKeyframe else { return }
        if received < .max { received += 1 }
    }

    public mutating func recordLost() {
        guard hasSeenKeyframe else { return }
        if lost < .max { lost += 1 }
    }

    public mutating func drain() -> (received: UInt32, lost: UInt32)? {
        defer {
            received = 0
            lost = 0
        }
        guard received > 0 || lost > 0 else { return nil }
        return (received, lost)
    }

    public static func lossRatio(received: UInt32, lost: UInt32) -> Double? {
        let total = UInt64(received) + UInt64(lost)
        guard total > 0 else { return nil }
        return Double(lost) / Double(total)
    }
}
