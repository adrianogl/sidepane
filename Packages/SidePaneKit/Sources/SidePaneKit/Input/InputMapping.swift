public struct InputMapping: Sendable, Equatable {
    public let frame: DisplayFrame

    public init(frame: DisplayFrame) {
        self.frame = frame
    }

    public func point(x: Float, y: Float) -> (x: Double, y: Double) {
        (frame.x + Self.clamp(Double(x)) * frame.width, frame.y + Self.clamp(Double(y)) * frame.height)
    }

    public func point(for event: InputEvent) -> (x: Double, y: Double) {
        point(x: event.x, y: event.y)
    }

    public func normalized(pointX: Double, pointY: Double) -> (x: Float, y: Float) {
        guard frame.width > 0, frame.height > 0 else { return (0, 0) }
        return (
            Float(Self.clamp((pointX - frame.x) / frame.width)),
            Float(Self.clamp((pointY - frame.y) / frame.height))
        )
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}
