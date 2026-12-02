public enum ControlMessageError: Error, Equatable, Sendable {
    case truncated
    case unknownType(UInt8)
    case unknownInputKind(UInt8)
    case invalidUTF8
    case invalidBool(UInt8)
    case trailingBytes
    case frameTooLarge(Int)
}
