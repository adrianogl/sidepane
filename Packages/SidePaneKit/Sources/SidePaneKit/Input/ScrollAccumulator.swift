public struct ScrollAccumulator: Sendable {
    private var remainderX = 0.0
    private var remainderY = 0.0

    public init() {}

    public mutating func consume(deltaX: Float, deltaY: Float) -> (x: Int32, y: Int32) {
        guard deltaX.isFinite, deltaY.isFinite else { return (0, 0) }
        let x = Self.take(Double(deltaX), remainder: &remainderX)
        let y = Self.take(Double(deltaY), remainder: &remainderY)
        return (x, y)
    }

    public mutating func reset() {
        remainderX = 0
        remainderY = 0
    }

    private static func take(_ delta: Double, remainder: inout Double) -> Int32 {
        let total = remainder + delta
        let whole = min(max(total.rounded(.towardZero), Double(Int32.min)), Double(Int32.max))
        remainder = total - whole
        return Int32(whole)
    }
}
