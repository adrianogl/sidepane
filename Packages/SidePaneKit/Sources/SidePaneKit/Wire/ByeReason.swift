public enum ByeReason: UInt8, Sendable, Equatable, CaseIterable {
    case closing = 0
    case unknownDevice = 1
    case unsupportedVersion = 2
    case displayUnavailable = 3
    case replaced = 4
    case busy = 5
    case useAsTrackpad = 6
    case trackpadEnded = 7
    case ended = 8

    public var carriesDeviceName: Bool {
        self == .busy || self == .useAsTrackpad
    }
}
