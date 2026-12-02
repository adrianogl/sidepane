public enum SecurityError: Error, Equatable, Sendable {
    case invalidPublicKey
    case weakSharedSecret
    case invalidNonceLength
    case sealedDataTooShort
    case authenticationFailed
    case replayedCounter
    case counterExhausted
    case commitmentMismatch
}
