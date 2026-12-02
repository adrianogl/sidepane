public enum ReassemblyEvent: Equatable, Sendable {
    case frame(EncodedFrame)
    case lost(frameID: UInt32)
}
