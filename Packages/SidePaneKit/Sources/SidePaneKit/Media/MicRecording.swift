public struct MicRecording: Sendable, Equatable {
    public var app: String
    public var device: String
    public var isBlackHole: Bool

    public init(app: String, device: String, isBlackHole: Bool) {
        self.app = app
        self.device = device
        self.isBlackHole = isBlackHole
    }
}
