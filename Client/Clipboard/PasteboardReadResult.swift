import SidePaneKit

enum PasteboardReadResult {
    case item(ClipboardItem)
    case tooLarge(ClipboardKind)
    case unavailable
}
