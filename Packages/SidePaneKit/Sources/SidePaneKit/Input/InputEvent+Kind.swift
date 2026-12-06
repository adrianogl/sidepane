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
        case pointerMove = 13
        case pointerDown = 14
        case pointerUp = 15
        case pointerSecondaryClick = 16

        public var isPencil: Bool {
            switch self {
            case .pencilDown, .pencilMove, .pencilUp: true
            default: false
            }
        }

        public var isRelativePointer: Bool {
            switch self {
            case .pointerMove, .pointerDown, .pointerUp, .pointerSecondaryClick: true
            default: false
            }
        }
    }
}
