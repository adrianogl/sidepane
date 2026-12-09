import SidePaneKit

enum ModifierBarAction {
    case modifier(KeyModifier)
    case key(SoftKeyboardKey)
    case functionKey(Int)
    case suggestion(String)
}
