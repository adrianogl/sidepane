public enum ModifierLatch: Sendable, Equatable {
    case off
    case once
    case locked

    var next: ModifierLatch {
        switch self {
        case .off: .once
        case .once: .locked
        case .locked: .off
        }
    }
}
