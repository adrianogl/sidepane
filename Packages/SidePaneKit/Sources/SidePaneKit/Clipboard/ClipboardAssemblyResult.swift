public enum ClipboardAssemblyResult: Sendable, Equatable {
    case pending
    case complete(ClipboardItem)
    case discarded
    case ignored
}
