public enum ClipboardKind: UInt8, Sendable, Equatable, CaseIterable {
    case text = 1
    case png = 2
    case jpeg = 3

    public var maxByteCount: Int {
        switch self {
        case .text: ClipboardConstants.maxTextByteCount
        case .png, .jpeg: ClipboardConstants.maxImageByteCount
        }
    }
}
