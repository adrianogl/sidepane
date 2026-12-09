public struct DisplayChangeRequest: Sendable, Equatable {
    public let sequence: UInt16
    public let display: ClientDisplay
    public let video: VideoSize

    public init(sequence: UInt16, display: ClientDisplay, video: VideoSize = .unspecified) {
        self.sequence = sequence
        self.display = display
        self.video = video
    }
}
