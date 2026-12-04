public enum SoftKeyboardKey: Sendable, Equatable, CaseIterable {
    case tab
    case backspace
    case enter

    public var usage: UInt16 {
        SoftKeyboardConstants.usageByKey[self] ?? 0
    }
}
