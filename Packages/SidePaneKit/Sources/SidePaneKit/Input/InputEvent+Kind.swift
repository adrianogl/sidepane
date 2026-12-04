extension InputEvent {
    public enum Kind: UInt8, Sendable, Equatable, CaseIterable {
        case touchDown = 1
        case touchMove = 2
        case touchUp = 3
        case scroll = 4
        case secondaryClick = 5
        case magnify = 6
        case rotate = 7
        case gestureEnd = 8
        case spaceSwipe = 9
        case pencilDown = 10
        case pencilMove = 11
        case pencilUp = 12

        public var isPencil: Bool {
            switch self {
            case .pencilDown, .pencilMove, .pencilUp: true
            default: false
            }
        }
    }
}
