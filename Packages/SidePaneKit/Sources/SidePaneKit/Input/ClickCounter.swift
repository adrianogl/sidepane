public struct ClickCounter: Sendable {
    private var lastTimestamp: UInt64?
    private var lastX = 0.0
    private var lastY = 0.0
    private var count = 0

    public init() {}

    public mutating func register(x: Double, y: Double, timestamp: UInt64, interval: UInt64) -> Int {
        let dx = x - lastX
        let dy = y - lastY
        let slop = InputConstants.doubleClickSlopPoints
        if let lastTimestamp, timestamp >= lastTimestamp, timestamp - lastTimestamp <= interval, dx * dx + dy * dy <= slop * slop {
            count += 1
        } else {
            count = 1
        }
        lastTimestamp = timestamp
        lastX = x
        lastY = y
        return count
    }

    public mutating func reset() {
        lastTimestamp = nil
        count = 0
    }
}
