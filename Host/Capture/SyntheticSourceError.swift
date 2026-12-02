import CoreVideo

enum SyntheticSourceError: Error {
    case poolCreationFailed(CVReturn)
}
