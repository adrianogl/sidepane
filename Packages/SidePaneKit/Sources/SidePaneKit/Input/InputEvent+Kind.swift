extension InputEvent {
    public enum Kind: UInt8, Sendable, Equatable, CaseIterable {
        case touchDown = 1
        case touchMove = 2
        case touchUp = 3
        case scroll = 4
        case secondaryClick = 5
    }
}
