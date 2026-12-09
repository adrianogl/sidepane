import SidePaneKit

enum MacKeyboardAction {
    case character(Character)
    case key(SoftKeyboardKey)
    case repeatLastKey
    case functionKey(Int)
    case modifier(KeyModifier)
    case capsLock
    case toggleSymbols
    case toggleEmoji
    case toggleDictation
    case suggestion(String)
    case dismiss
}
