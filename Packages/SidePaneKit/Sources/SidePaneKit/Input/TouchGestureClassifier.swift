public struct TouchGestureClassifier: Sendable {
    private enum State: Sendable {
        case idle
        case pending
        case dragging
        case longPressed
        case scrolling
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
        guard state == .pending, timestamp &- startTime >= InputConstants.longPressNanoseconds else { return .none }
        state = .longPressed
        return GestureOutput(event(.secondaryClick, startX, startY, timestamp))
    }

    private mutating func began(_ sample: TouchSample) -> GestureOutput {
        if sample.touchCount >= InputConstants.ignoredTouchCount {
            let output = releaseIfDragging(sample.timestamp)
            state = .ignored
            return output
        }
        if state == .ignored {
            return .none
        }
        if sample.touchCount >= 2 {
            let output = releaseIfDragging(sample.timestamp)
            state = .scrolling
            lastX = sample.x
            lastY = sample.y
            return output
        }
        state = .pending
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
            if dx * dx + dy * dy > InputConstants.slopPoints * InputConstants.slopPoints {
                state = .dragging
                lastX = sample.x
                lastY = sample.y
                return GestureOutput(
                    event(.touchDown, startX, startY, sample.timestamp),
                    event(.touchMove, sample.x, sample.y, sample.timestamp)
                )
            }
            if sample.timestamp &- startTime >= InputConstants.longPressNanoseconds {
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
        case .idle, .longPressed, .scrolling, .ignored:
            return .none
        case .dragging:
            return GestureOutput(event(.touchUp, sample.x, sample.y, sample.timestamp))
        case .pending:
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
        let output = releaseIfDragging(sample.timestamp)
        state = .idle
        return output
    }

    private func releaseIfDragging(_ timestamp: UInt64) -> GestureOutput {
        state == .dragging ? GestureOutput(event(.touchUp, lastX, lastY, timestamp)) : .none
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
