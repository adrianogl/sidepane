public struct DisplayChangeTracker: Sendable {
    public private(set) var current: ClientDisplay?
    public private(set) var desired: ClientDisplay?
    public private(set) var pending: DisplayChangeRequest?
    private var pendingSince: ContinuousClock.Instant?
    private var nextSequence: UInt16 = 1
    private let timeout: Duration

    public init(timeout: Duration = SidePaneConstants.displayChangeTimeout) {
        self.timeout = timeout
    }

    public mutating func reset(current: ClientDisplay, now: ContinuousClock.Instant) -> DisplayChangeRequest? {
        self.current = current
        pending = nil
        pendingSince = nil
        nextSequence = 1
        return issueIfNeeded(now: now)
    }

    public mutating func want(_ display: ClientDisplay, now: ContinuousClock.Instant) -> DisplayChangeRequest? {
        desired = display
        return issueIfNeeded(now: now)
    }

    public mutating func received(sequence: UInt16, width: UInt16, height: UInt16, now: ContinuousClock.Instant) -> DisplayChangeOutcome {
        guard let request = pending, request.sequence == sequence else { return .stale }
        pending = nil
        pendingSince = nil
        guard request.display.streams(width: width, height: height) else {
            let shown = (current ?? request.display).resolving(streamWidth: width, streamHeight: height)
            current = shown
            let next = desired == request.display ? nil : issueIfNeeded(now: now)
            return .refused(shown, next: next)
        }
        current = request.display
        return .applied(request.display, next: issueIfNeeded(now: now))
    }

    public func isOverdue(now: ContinuousClock.Instant) -> Bool {
        guard let pendingSince else { return false }
        return now - pendingSince >= timeout
    }

    private mutating func issueIfNeeded(now: ContinuousClock.Instant) -> DisplayChangeRequest? {
        guard pending == nil, let current, let desired, desired != current else { return nil }
        let request = DisplayChangeRequest(sequence: nextSequence, display: desired)
        nextSequence &+= 1
        pending = request
        pendingSince = now
        return request
    }
}
