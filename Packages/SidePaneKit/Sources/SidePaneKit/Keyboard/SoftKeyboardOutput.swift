public enum SoftKeyboardOutput: Sendable, Equatable {
    case text(String)
    case key(KeyStroke)
}
