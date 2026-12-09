import Foundation

public struct TouchGestureClassifier: Sendable {
    private enum State: Sendable {
        case idle
        case pending
        case dragging
        case longPressed
        case twoFingerPending
        case scrolling
        case transforming
        case threeFingerPending
        case ignored
    }

    public let viewWidth: Double
    public let viewHeight: Double
    private var state = State.idle
    private var startX = 0.0
    private var startY = 0.0
    private var startTime: UInt64 = 0
    private var lastX = 0.0
    private var lastY = 0.0
    private var startSpan = 0.0
    private var lastSpan = 0.0
    private var lastAngle = 0.0
    private var rotationTotal = 0.0
    private var isRotating = false
    private var isRotationGesture = false
    private var movedBeyondSlop = false

    public var isTwoFingerGestureActive: Bool {
        state == .scrolling || state == .transforming
    }

    public init(viewWidth: Double, viewHeight: Double) {
        self.viewWidth = viewWidth
        self.viewHeight = viewHeight
    }

    public mutating func process(_ sample: TouchSample) -> GestureOutput {
        switch sample.phase {
        case .began: return began(sample)
        case .moved: return moved(sample)
        case .ended: return ended(sample)
        case .cancelled: return cancelled(sample)
        }
    }

    public mutating func tick(timestamp: UInt64) -> GestureOutput {
        guard state == .pending else { return .none }
        let elapsed = timestamp &- startTime
        if movedBeyondSlop {
            return elapsed >= InputConstants.secondFingerWindowNanoseconds ? startDrag(lastX, lastY, timestamp) : .none
        }
        guard elapsed >= InputConstants.longPressNanoseconds else { return .none }
        state = .longPressed
        return GestureOutput(event(.secondaryClick, startX, startY, timestamp))
    }

    private mutating func began(_ sample: TouchSample) -> GestureOutput {
        if sample.touchCount >= InputConstants.ignoredTouchCount {
            let output = closeCurrent(sample.timestamp)
            state = .ignored
            return output
        }
        if state == .ignored || state == .threeFingerPending {
            return .none
        }
        if sample.touchCount >= InputConstants.swipeTouchCount {
            let output = closeCurrent(sample.timestamp)
            state = .threeFingerPending
            startX = sample.x
            startY = sample.y
            return output
        }
        if sample.touchCount >= 2 {
            if state == .twoFingerPending || state == .scrolling || state == .transforming {
                return .none
            }
            let closing = closeCurrent(sample.timestamp).first
            state = .twoFingerPending
            startX = sample.x
            startY = sample.y
            lastX = sample.x
            lastY = sample.y
            startSpan = sample.span
            lastSpan = sample.span
            lastAngle = sample.angle
            rotationTotal = 0
            isRotating = false
            isRotationGesture = false
            let pointerMove = event(.touchMove, sample.x, sample.y, sample.timestamp)
            return GestureOutput(closing ?? pointerMove, closing == nil ? nil : pointerMove)
        }
        state = .pending
        movedBeyondSlop = false
        startX = sample.x
        startY = sample.y
        startTime = sample.timestamp
        lastX = sample.x
        lastY = sample.y
        return .none
    }

    private mutating func moved(_ sample: TouchSample) -> GestureOutput {
        switch state {
        case .idle, .longPressed, .ignored:
            return .none
        case .twoFingerPending:
            let angleDelta = trackRotation(sample.angle)
            return decideTwoFingers(sample, angleDelta: angleDelta)
        case .transforming:
            let angleDelta = trackRotation(sample.angle)
            return transform(sample, angleDelta: angleDelta)
        case .threeFingerPending:
            return decideSwipe(sample)
        case .scrolling:
            let dx = sample.x - lastX
            let dy = sample.y - lastY
            lastX = sample.x
            lastY = sample.y
            return GestureOutput(event(.scroll, sample.x, sample.y, sample.timestamp, dx, dy))
        case .dragging:
            lastX = sample.x
            lastY = sample.y
            return GestureOutput(event(.touchMove, sample.x, sample.y, sample.timestamp))
        case .pending:
            let dx = sample.x - startX
            let dy = sample.y - startY
            lastX = sample.x
            lastY = sample.y
            if dx * dx + dy * dy > InputConstants.slopPoints * InputConstants.slopPoints {
                movedBeyondSlop = true
            }
            let elapsed = sample.timestamp &- startTime
            if movedBeyondSlop {
                return elapsed >= InputConstants.secondFingerWindowNanoseconds ? startDrag(sample.x, sample.y, sample.timestamp) : .none
            }
            if elapsed >= InputConstants.longPressNanoseconds {
                state = .longPressed
                return GestureOutput(event(.secondaryClick, startX, startY, sample.timestamp))
            }
            return .none
        }
    }

    private mutating func ended(_ sample: TouchSample) -> GestureOutput {
        let current = state
        state = .idle
        switch current {
        case .idle, .longPressed, .twoFingerPending, .scrolling, .threeFingerPending, .ignored:
            return .none
        case .transforming:
            return GestureOutput(event(.gestureEnd, lastX, lastY, sample.timestamp))
        case .dragging:
            return GestureOutput(event(.touchUp, sample.x, sample.y, sample.timestamp))
        case .pending:
            if movedBeyondSlop {
                return GestureOutput(
                    event(.touchDown, startX, startY, startTime),
                    event(.touchUp, sample.x, sample.y, sample.timestamp)
                )
            }
            if sample.timestamp &- startTime >= InputConstants.longPressNanoseconds {
                return GestureOutput(event(.secondaryClick, startX, startY, sample.timestamp))
            }
            return GestureOutput(
                event(.touchDown, startX, startY, startTime),
                event(.touchUp, startX, startY, sample.timestamp)
            )
        }
    }

    private mutating func cancelled(_ sample: TouchSample) -> GestureOutput {
        let output = closeCurrent(sample.timestamp)
        state = .idle
        return output
    }

    private mutating func startDrag(_ x: Double, _ y: Double, _ timestamp: UInt64) -> GestureOutput {
        state = .dragging
        lastX = x
        lastY = y
        return GestureOutput(
            event(.touchDown, startX, startY, timestamp),
            event(.touchMove, x, y, timestamp)
        )
    }

    private mutating func trackRotation(_ angle: Double) -> Double {
        let delta = AngleDelta.between(lastAngle, angle)
        lastAngle = angle
        rotationTotal += delta
        return delta
    }

    private mutating func decideTwoFingers(_ sample: TouchSample, angleDelta: Double) -> GestureOutput {
        let translation = hypot(sample.x - startX, sample.y - startY)
        let spanChange = abs(sample.span - startSpan)
        let scaleChange = startSpan > 0 ? spanChange / startSpan : 0
        let arc = abs(rotationTotal) * sample.span
        let rotationDegrees = abs(rotationTotal) * InputConstants.degreesPerRadian
        let isPinch = scaleChange >= InputConstants.pinchMinScaleChange && spanChange > translation
        let isRotation = rotationDegrees >= InputConstants.rotationMinDegrees && arc > translation
        if isPinch || isRotation {
            let pinchStrength = scaleChange / InputConstants.pinchMinScaleChange
            let rotationStrength = rotationDegrees / InputConstants.rotationMinDegrees
            isRotationGesture = isRotation && (!isPinch || rotationStrength > pinchStrength)
            state = .transforming
            return transform(sample, angleDelta: angleDelta)
        }
        guard translation >= InputConstants.twoFingerSlopPoints, translation > spanChange, translation > arc else { return .none }
        state = .scrolling
        lastX = sample.x
        lastY = sample.y
        return GestureOutput(event(.scroll, sample.x, sample.y, sample.timestamp, sample.x - startX, sample.y - startY))
    }

    private mutating func transform(_ sample: TouchSample, angleDelta: Double) -> GestureOutput {
        let magnification = lastSpan > 0 && sample.span > 0 ? sample.span / lastSpan - 1 : 0
        if sample.span > 0 {
            lastSpan = sample.span
        }
        lastX = sample.x
        lastY = sample.y
        guard isRotationGesture else {
            return magnification == 0 ? .none : GestureOutput(event(.magnify, sample.x, sample.y, sample.timestamp, magnification))
        }
        let rotation: Double
        if isRotating {
            rotation = -angleDelta * InputConstants.degreesPerRadian
        } else {
            isRotating = true
            rotation = -rotationTotal * InputConstants.degreesPerRadian
        }
        return rotation == 0 ? .none : GestureOutput(event(.rotate, sample.x, sample.y, sample.timestamp, rotation))
    }

    private mutating func decideSwipe(_ sample: TouchSample) -> GestureOutput {
        let dx = sample.x - startX
        let dy = sample.y - startY
        guard hypot(dx, dy) >= InputConstants.swipeMinPoints else { return .none }
        if abs(dx) >= abs(dy) * InputConstants.swipeAxisRatio {
            state = .ignored
            return GestureOutput(event(.spaceSwipe, startX, startY, sample.timestamp, dx < 0 ? -1 : 1, 0))
        }
        if abs(dy) >= abs(dx) * InputConstants.swipeAxisRatio {
            state = .ignored
            return GestureOutput(event(.spaceSwipe, startX, startY, sample.timestamp, 0, dy < 0 ? -1 : 1))
        }
        return .none
    }

    private func closeCurrent(_ timestamp: UInt64) -> GestureOutput {
        switch state {
        case .dragging:
            return GestureOutput(event(.touchUp, lastX, lastY, timestamp))
        case .transforming:
            return GestureOutput(event(.gestureEnd, lastX, lastY, timestamp))
        default:
            return .none
        }
    }

    private func event(
        _ kind: InputEvent.Kind,
        _ x: Double,
        _ y: Double,
        _ timestamp: UInt64,
        _ deltaX: Double = 0,
        _ deltaY: Double = 0
    ) -> InputEvent {
        InputEvent(
            kind: kind,
            x: Float(min(max(viewWidth > 0 ? x / viewWidth : 0, 0), 1)),
            y: Float(min(max(viewHeight > 0 ? y / viewHeight : 0, 0), 1)),
            deltaX: Float(deltaX),
            deltaY: Float(deltaY),
            timestamp: timestamp
        )
    }
}
