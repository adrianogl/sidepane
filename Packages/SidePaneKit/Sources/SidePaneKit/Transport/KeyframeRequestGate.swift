public struct KeyframeRequestGate: Sendable, Equatable {
    private var lastRequestAt: UInt64?
    private var isAwaitingKeyframe = false

    public init() {}

    public mutating func shouldRequest(now: UInt64, minimumInterval: UInt64) -> Bool {
        if let lastRequestAt {
            let elapsed = now >= lastRequestAt ? now - lastRequestAt : 0
            let wait = isAwaitingKeyframe ? WireConstants.keyframeResponseTimeoutNanoseconds : minimumInterval
            guard elapsed >= wait else { return false }
        }
        lastRequestAt = now
        isAwaitingKeyframe = true
        return true
    }

    public mutating func keyframeReceived() {
        isAwaitingKeyframe = false
    }
}
