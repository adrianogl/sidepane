public enum MacKeyKind: Sendable, Hashable {
    case character(unshifted: Character, shifted: Character)
    case key(SoftKeyboardKey)
    case modifier(KeyModifier)
    case capsLock
    case emoji
    case symbols
    case dictation
    case dismiss
}
