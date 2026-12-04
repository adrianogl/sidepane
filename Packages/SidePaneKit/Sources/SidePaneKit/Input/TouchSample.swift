public struct TouchSample: Sendable, Equatable {
    public let phase: TouchPhase
    public let timestamp: UInt64
    public let x: Double
    public let y: Double
    public let touchCount: Int
    public let span: Double
    public let angle: Double

    public init(
        phase: TouchPhase,
        timestamp: UInt64,
        x: Double,
        y: Double,
        touchCount: Int = 1,
        span: Double = 0,
        angle: Double = 0
    ) {
        self.phase = phase
        self.timestamp = timestamp
        self.x = x
        self.y = y
        self.touchCount = touchCount
        self.span = span
        self.angle = angle
    }
}
