public struct DisplayChangeRequest: Sendable, Equatable {
    public let sequence: UInt16
    public let display: ClientDisplay

    public init(sequence: UInt16, display: ClientDisplay) {
        self.sequence = sequence
        self.display = display
    }
}
