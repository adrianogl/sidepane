public enum ByeReason: UInt8, Sendable, Equatable, CaseIterable {
    case closing = 0
    case unknownDevice = 1
    case unsupportedVersion = 2
    case displayUnavailable = 3
    case replaced = 4
    case busy = 5
}
