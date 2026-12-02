public enum ReassemblyEvent: Equatable, Sendable {
    case frame(EncodedFrame)
    case lost(frameID: UInt32)
    case nack(frameID: UInt32, fragments: [UInt16])
}
