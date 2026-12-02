import Foundation

public struct ScrollMomentum: Sendable {
    public private(set) var isActive = false
    private var velocityX = 0.0
    private var velocityY = 0.0
    private var lastTimestamp: UInt64?
    private var x: Float = 0
    private var y: Float = 0

    public init() {}

    public mutating func track(_ event: InputEvent) {
        guard event.kind == .scroll else { return }
        defer {
            lastTimestamp = event.timestamp
            x = event.x
            y = event.y
        }
        guard let lastTimestamp, event.timestamp > lastTimestamp,
              event.timestamp - lastTimestamp <= InputConstants.momentumMaxSampleGapNanoseconds
        else {
            velocityX = 0
            velocityY = 0
            return
        }
        let interval = max(
            Double(event.timestamp - lastTimestamp) / InputConstants.nanosecondsPerSecond,
            InputConstants.momentumMinSampleIntervalSeconds
        )
        let weight = InputConstants.momentumVelocitySmoothing
        velocityX = weight * velocityX + (1 - weight) * Double(event.deltaX) / interval
        velocityY = weight * velocityY + (1 - weight) * Double(event.deltaY) / interval
    }

    public mutating func release(timestamp: UInt64) {
        guard !isActive else { return }
        guard let lastTimestamp,
              timestamp &- lastTimestamp <= InputConstants.momentumMaxSampleGapNanoseconds,
              speed >= InputConstants.momentumMinSpeed
        else {
            stop()
            return
        }
        let limit = InputConstants.momentumMaxSpeed / speed
        if limit < 1 {
            velocityX *= limit
            velocityY *= limit
        }
        isActive = true
        self.lastTimestamp = timestamp
    }

    public mutating func step(timestamp: UInt64) -> InputEvent? {
        guard isActive, let lastTimestamp, timestamp > lastTimestamp else { return nil }
        let elapsed = Double(timestamp - lastTimestamp)
        let decay = pow(InputConstants.momentumDecayPerMillisecond, elapsed / InputConstants.nanosecondsPerMillisecond)
        let seconds = elapsed / InputConstants.nanosecondsPerSecond
        let deltaX = velocityX * seconds
        let deltaY = velocityY * seconds
        velocityX *= decay
        velocityY *= decay
        self.lastTimestamp = timestamp
        if speed < InputConstants.momentumStopSpeed {
            stop()
        }
        return InputEvent(kind: .scroll, x: x, y: y, deltaX: Float(deltaX), deltaY: Float(deltaY), timestamp: timestamp)
    }

    public mutating func stop() {
        isActive = false
        velocityX = 0
        velocityY = 0
        lastTimestamp = nil
    }

    private var speed: Double {
        (velocityX * velocityX + velocityY * velocityY).squareRoot()
    }
}
