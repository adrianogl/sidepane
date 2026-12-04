public enum AudioJitterOutput<Frame: Sendable>: Sendable {
    case waiting
    case frame(Frame)
    case missing
}
