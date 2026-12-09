public struct MacKeySpec: Sendable, Hashable, Identifiable {
    public let id: String
    public let kind: MacKeyKind
    public let width: Double
    public let isStackedUnderPrevious: Bool

    public init(id: String, kind: MacKeyKind, width: Double = 1, isStackedUnderPrevious: Bool = false) {
        self.id = id
        self.kind = kind
        self.width = width
        self.isStackedUnderPrevious = isStackedUnderPrevious
    }
}
