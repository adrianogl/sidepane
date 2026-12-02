public struct InputEvent: Sendable, Equatable {
    public let kind: Kind
    public let x: Float
    public let y: Float
    public let deltaX: Float
    public let deltaY: Float
    public let timestamp: UInt64

    public init(kind: Kind, x: Float, y: Float, deltaX: Float = 0, deltaY: Float = 0, timestamp: UInt64) {
        self.kind = kind
        self.x = x
        self.y = y
        self.deltaX = deltaX
        self.deltaY = deltaY
        self.timestamp = timestamp
    }
}
