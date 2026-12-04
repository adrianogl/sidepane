import Foundation
import SidePaneKit

enum PasteboardReadResult {
    case item(ClipboardItem)
    case image(Data)
    case concealed
    case unsupported
    case tooLarge(ClipboardKind)
}
