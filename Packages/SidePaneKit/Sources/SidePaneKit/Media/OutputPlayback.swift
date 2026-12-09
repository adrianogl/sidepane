public struct OutputPlayback: Sendable, Equatable {
    public var app: String
    public var device: String
    public var isSilencedOutput: Bool

    public init(app: String, device: String, isSilencedOutput: Bool) {
        self.app = app
        self.device = device
        self.isSilencedOutput = isSilencedOutput
    }
}
