public struct PencilFlags: OptionSet, Sendable, Equatable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let hovering = PencilFlags(rawValue: 1 << 0)
    public static let leavesProximity = PencilFlags(rawValue: 1 << 1)
    public static let known: PencilFlags = [.hovering, .leavesProximity]
}
