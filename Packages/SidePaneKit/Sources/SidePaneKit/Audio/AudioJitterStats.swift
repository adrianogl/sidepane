public struct AudioJitterStats: Equatable, Sendable {
    public var received = 0
    public var late = 0
    public var concealed = 0
    public var skipped = 0
    public var underruns = 0

    public init() {}
}
