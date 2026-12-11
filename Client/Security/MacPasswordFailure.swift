enum MacPasswordFailure: Error {
    case canceled
    case missing
    case authenticationFailed
    case biometryUnavailable
}
