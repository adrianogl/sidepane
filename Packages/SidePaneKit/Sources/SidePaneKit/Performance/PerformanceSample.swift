public struct PerformanceSample: Sendable, Equatable {
    public var host: HostStreamStats?
    public var hasVideo: Bool
    public var lossPercent: Double
    public var decodeP95Milliseconds: Double?
    public var displayP95Milliseconds: Double?
    public var droppedFramesPerSecond: Double

    public init(
        host: HostStreamStats?,
        hasVideo: Bool,
        lossPercent: Double,
        decodeP95Milliseconds: Double?,
        displayP95Milliseconds: Double?,
        droppedFramesPerSecond: Double
    ) {
        self.host = host
        self.hasVideo = hasVideo
        self.lossPercent = lossPercent
        self.decodeP95Milliseconds = decodeP95Milliseconds
        self.displayP95Milliseconds = displayP95Milliseconds
        self.droppedFramesPerSecond = droppedFramesPerSecond
    }
}
