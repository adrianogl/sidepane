public enum SecretTextResult: UInt8, Sendable, Equatable, CaseIterable {
    case typed = 0
    case noSecureField = 1
    case unsupportedCharacter = 2
}
