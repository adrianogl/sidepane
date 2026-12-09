public struct MacKeyboardRow: Sendable, Hashable {
    public let keys: [MacKeySpec]

    public var totalWidth: Double {
        keys.filter { !$0.isStackedUnderPrevious }.reduce(0) { $0 + $1.width }
    }
}
