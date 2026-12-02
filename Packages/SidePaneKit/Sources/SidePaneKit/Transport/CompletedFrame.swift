struct CompletedFrame: Sendable {
    let firstSeen: ContinuousClock.Instant
    let frame: EncodedFrame
}
