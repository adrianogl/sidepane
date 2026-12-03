public enum CameraStatus: UInt8, Sendable, Equatable, CaseIterable {
    case off = 0
    case requested = 1
    case on = 2
    case denied = 3
    case unavailable = 4
}
