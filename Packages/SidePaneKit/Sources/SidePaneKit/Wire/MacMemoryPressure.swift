public enum MacMemoryPressure: UInt8, Sendable, Equatable {
    case normal = 0
    case warning = 1
    case critical = 2
}
