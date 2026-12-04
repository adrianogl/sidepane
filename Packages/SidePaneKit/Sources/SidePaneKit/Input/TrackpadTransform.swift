public struct TrackpadTransform: Sendable {
    private var isPinching = false
    private var isRotating = false
    private var isOpen = false
    private var lastScale = 1.0
    private var lastRotation = 0.0

    public init() {}

    public mutating func pinch(_ phase: TouchPhase, scale: Double, x: Float, y: Float, timestamp: UInt64) -> InputEvent? {
        switch phase {
        case .began, .moved:
            if phase == .began || !isPinching {
                isPinching = true
                lastScale = 1
            }
            guard scale > 0, lastScale > 0, scale.isFinite else { return nil }
            let magnification = scale / lastScale - 1
            lastScale = scale
            return open(.magnify, magnification, x: x, y: y, timestamp: timestamp)
        case .ended, .cancelled:
            isPinching = false
            return closeIfIdle(x: x, y: y, timestamp: timestamp)
        }
    }

    public mutating func rotation(_ phase: TouchPhase, radians: Double, x: Float, y: Float, timestamp: UInt64) -> InputEvent? {
        switch phase {
        case .began, .moved:
            if phase == .began || !isRotating {
                isRotating = true
                lastRotation = 0
            }
            guard radians.isFinite else { return nil }
            let degrees = -(radians - lastRotation) * InputConstants.degreesPerRadian
            lastRotation = radians
            return open(.rotate, degrees, x: x, y: y, timestamp: timestamp)
        case .ended, .cancelled:
            isRotating = false
            return closeIfIdle(x: x, y: y, timestamp: timestamp)
        }
    }

    private mutating func open(_ kind: InputEvent.Kind, _ value: Double, x: Float, y: Float, timestamp: UInt64) -> InputEvent? {
        guard value != 0 else { return nil }
        isOpen = true
        return InputEvent(kind: kind, x: x, y: y, deltaX: Float(value), timestamp: timestamp)
    }

    private mutating func closeIfIdle(x: Float, y: Float, timestamp: UInt64) -> InputEvent? {
        guard !isPinching, !isRotating, isOpen else { return nil }
        isOpen = false
        return InputEvent(kind: .gestureEnd, x: x, y: y, timestamp: timestamp)
    }
}
