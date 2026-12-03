public struct KeyStroke: Sendable, Equatable {
    public let usage: UInt16
    public let isDown: Bool

    public init(usage: UInt16, isDown: Bool) {
        self.usage = usage
        self.isDown = isDown
    }
}
