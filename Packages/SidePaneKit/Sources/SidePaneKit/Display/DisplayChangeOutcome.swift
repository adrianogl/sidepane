public enum DisplayChangeOutcome: Sendable, Equatable {
    case applied(ClientDisplay, next: DisplayChangeRequest?)
    case refused(ClientDisplay, next: DisplayChangeRequest?)
    case stale
}
