public struct GestureOutput: Sendable, Equatable {
    public private(set) var first: InputEvent?
    public private(set) var second: InputEvent?

    public static let none = GestureOutput()

    public var count: Int {
        (first == nil ? 0 : 1) + (second == nil ? 0 : 1)
    }

    public var events: [InputEvent] {
        [first, second].compactMap { $0 }
    }

    init(_ first: InputEvent? = nil, _ second: InputEvent? = nil) {
        self.first = first
        self.second = second
    }
}
