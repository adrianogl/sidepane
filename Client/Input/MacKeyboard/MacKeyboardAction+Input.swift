extension MacKeyboardAction {
    var sendsInput: Bool {
        switch self {
        case .character, .key, .repeatLastKey, .functionKey, .modifier, .suggestion:
            true
        case .capsLock, .toggleSymbols, .toggleEmoji, .toggleDictation, .dismiss:
            false
        }
    }
}
