public struct PencilThrottle: Sendable {
    private var lastSent: UInt64?

    public init() {}

    public mutating func allows(_ event: InputEvent) -> Bool {
        switch event.kind {
        case .pencilDown:
            lastSent = event.timestamp
            return true
        case .pencilUp:
            lastSent = nil
            return true
        case .pencilMove:
            if let lastSent, event.timestamp >= lastSent, event.timestamp - lastSent < PencilConstants.minMoveIntervalNanoseconds {
                return false
            }
            lastSent = event.timestamp
            return true
        default:
            return true
        }
    }
}
