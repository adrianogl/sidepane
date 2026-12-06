enum TrackpadGestureState: Sendable, Equatable {
    case idle
    case pending
    case moving
    case dragArmed
    case dragging
    case twoFingerPending
    case scrolling
    case ignored
}
