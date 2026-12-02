public struct PresentationTimeline: Sendable, Equatable {
    private var lastCapture: UInt64?
    private var lastPresentation: UInt64 = 0

    public init() {}

    public mutating func presentationTime(forCapture captureTimestamp: UInt64) -> UInt64 {
        defer { lastCapture = captureTimestamp }
        guard let lastCapture else {
            lastPresentation = captureTimestamp
            return captureTimestamp
        }
        let elapsed = captureTimestamp > lastCapture ? captureTimestamp - lastCapture : 0
        let step = min(max(elapsed, ClockConstants.minPresentationStepNanoseconds), ClockConstants.maxPresentationGapNanoseconds)
        lastPresentation += step
        return lastPresentation
    }
}
