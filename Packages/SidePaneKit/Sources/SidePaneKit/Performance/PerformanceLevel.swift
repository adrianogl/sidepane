public enum PerformanceLevel: Int, Sendable, Comparable {
    case good
    case warning
    case critical

    public static func < (lhs: PerformanceLevel, rhs: PerformanceLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
