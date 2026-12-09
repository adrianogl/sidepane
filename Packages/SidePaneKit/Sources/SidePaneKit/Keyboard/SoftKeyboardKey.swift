public enum SoftKeyboardKey: Sendable, Hashable, CaseIterable {
    case tab
    case backspace
    case enter
    case escape
    case leftArrow
    case rightArrow
    case upArrow
    case downArrow

    public var usage: UInt16 {
        SoftKeyboardConstants.usageByKey[self] ?? 0
    }
}
