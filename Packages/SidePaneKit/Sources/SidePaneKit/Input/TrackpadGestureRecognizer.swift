public struct TrackpadGestureRecognizer: Sendable {
    private var state = TrackpadGestureState.idle
    private var startX = 0.0
    private var startY = 0.0
    private var startTime: UInt64 = 0
    private var lastX = 0.0
    private var lastY = 0.0
    private var lastTime: UInt64 = 0
    private var lastTapEnd: UInt64?

    public init() {}

    public var isDragging: Bool { state == .dragging }

    public mutating func process(_ sample: TouchSample) -> [InputEvent] {
        switch sample.phase {
        case .began: began(sample)
        case .moved: moved(sample)
        case .ended: ended(sample)
        case .cancelled: cancel(timestamp: sample.timestamp)
        }
    }

    public mutating func cancel(timestamp: UInt64) -> [InputEvent] {
        let release = state == .dragging ? [event(.pointerUp, timestamp)] : []
        state = .idle
        lastTapEnd = nil
        return release
    }

    private mutating func began(_ sample: TouchSample) -> [InputEvent] {
        if sample.touchCount >= InputConstants.swipeTouchCount {
            let release = cancel(timestamp: sample.timestamp)
            state = .ignored
            return release
        }
        if state == .ignored {
            return []
        }
        if sample.touchCount == 2 {
            guard state != .twoFingerPending, state != .scrolling else { return [] }
            let release = state == .dragging ? [event(.pointerUp, sample.timestamp)] : []
            state = .twoFingerPending
            lastTapEnd = nil
            remember(sample, asStart: true)
            return release
        }
        guard state == .idle else { return [] }
        let isSecondTap = lastTapEnd.map { sample.timestamp &- $0 <= TrackpadConstants.doubleTapNanoseconds } ?? false
        state = isSecondTap ? .dragArmed : .pending
        remember(sample, asStart: true)
        return []
    }

    private mutating func moved(_ sample: TouchSample) -> [InputEvent] {
        switch state {
        case .idle, .ignored:
            return []
        case .pending, .dragArmed:
            guard sample.touchCount == 1, distance(fromStart: sample) > TrackpadConstants.slopPoints else { return [] }
            let pressing = state == .dragArmed
            state = pressing ? .dragging : .moving
            lastTapEnd = nil
            let move = pointerMove(to: sample)
            return pressing ? [event(.pointerDown, sample.timestamp)] + move : move
        case .moving, .dragging:
            guard sample.touchCount == 1 else { return [] }
            return pointerMove(to: sample)
        case .twoFingerPending:
            guard sample.touchCount == 2, distance(fromStart: sample) > TrackpadConstants.twoFingerSlopPoints else { return [] }
            state = .scrolling
            let scroll = event(.scroll, sample.timestamp, sample.x - startX, sample.y - startY)
            remember(sample, asStart: false)
            return [scroll]
        case .scrolling:
            guard sample.touchCount == 2 else { return [] }
            let scroll = event(.scroll, sample.timestamp, sample.x - lastX, sample.y - lastY)
            remember(sample, asStart: false)
            return [scroll]
        }
    }

    private mutating func ended(_ sample: TouchSample) -> [InputEvent] {
        let current = state
        state = .idle
        let isQuick = sample.timestamp &- startTime <= TrackpadConstants.tapMaxNanoseconds
        switch current {
        case .pending:
            guard isQuick else { return [] }
            lastTapEnd = sample.timestamp
            return click(sample.timestamp)
        case .dragArmed:
            lastTapEnd = nil
            return isQuick ? click(sample.timestamp) : []
        case .dragging:
            return [event(.pointerUp, sample.timestamp)]
        case .twoFingerPending:
            return isQuick ? [event(.pointerSecondaryClick, sample.timestamp)] : []
        case .idle, .moving, .scrolling, .ignored:
            return []
        }
    }

    private mutating func pointerMove(to sample: TouchSample) -> [InputEvent] {
        let dx = sample.x - lastX
        let dy = sample.y - lastY
        let seconds = Double(sample.timestamp &- lastTime) / InputConstants.nanosecondsPerSecond
        remember(sample, asStart: false)
        guard dx != 0 || dy != 0 else { return [] }
        let gain = TrackpadAcceleration.gain(distance: (dx * dx + dy * dy).squareRoot(), seconds: seconds)
        return [event(.pointerMove, sample.timestamp, dx * gain, dy * gain)]
    }

    private func click(_ timestamp: UInt64) -> [InputEvent] {
        [event(.pointerDown, timestamp), event(.pointerUp, timestamp)]
    }

    private func distance(fromStart sample: TouchSample) -> Double {
        let dx = sample.x - startX
        let dy = sample.y - startY
        return (dx * dx + dy * dy).squareRoot()
    }

    private mutating func remember(_ sample: TouchSample, asStart: Bool) {
        if asStart {
            startX = sample.x
            startY = sample.y
            startTime = sample.timestamp
        }
        lastX = sample.x
        lastY = sample.y
        lastTime = sample.timestamp
    }

    private func event(_ kind: InputEvent.Kind, _ timestamp: UInt64, _ deltaX: Double = 0, _ deltaY: Double = 0) -> InputEvent {
        InputEvent(kind: kind, x: 0, y: 0, deltaX: Float(deltaX), deltaY: Float(deltaY), timestamp: timestamp)
    }
}
