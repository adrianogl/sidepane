public struct PencilTracker: Sendable {
    public private(set) var state = PencilTrackerState.outOfProximity

    public init() {}

    public mutating func process(_ event: InputEvent) -> [PencilAction] {
        let flags = event.pencil.flags
        switch (event.kind, state) {
        case (.pencilDown, .touching):
            return [.drag]
        case (.pencilDown, .hovering):
            state = .touching
            return [.down]
        case (.pencilDown, .outOfProximity):
            state = .touching
            return [.enterProximity, .down]
        case (.pencilMove, .touching):
            return flags.contains(.hovering) ? [] : [.drag]
        case (.pencilMove, .hovering):
            return flags.contains(.hovering) ? [.hover] : []
        case (.pencilMove, .outOfProximity):
            guard flags.contains(.hovering) else { return [] }
            state = .hovering
            return [.enterProximity, .hover]
        case (.pencilUp, .touching):
            guard flags.contains(.leavesProximity) else {
                state = .hovering
                return [.up]
            }
            state = .outOfProximity
            return [.up, .leaveProximity]
        case (.pencilUp, .hovering):
            guard flags.contains(.leavesProximity) else { return [] }
            state = .outOfProximity
            return [.leaveProximity]
        case (.pencilUp, .outOfProximity):
            return []
        case (_, .touching):
            return [.dropTouch]
        case (_, .hovering):
            state = .outOfProximity
            return [.leaveProximity, .passTouch]
        case (_, .outOfProximity):
            return [.passTouch]
        }
    }

    public mutating func reset() -> [PencilAction] {
        defer { state = .outOfProximity }
        switch state {
        case .touching: return [.up, .leaveProximity]
        case .hovering: return [.leaveProximity]
        case .outOfProximity: return []
        }
    }
}
