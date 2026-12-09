public struct OtherMicApp: Sendable, Equatable {
    public var app: String
    public var device: String

    public init(app: String, device: String) {
        self.app = app
        self.device = device
    }
}
