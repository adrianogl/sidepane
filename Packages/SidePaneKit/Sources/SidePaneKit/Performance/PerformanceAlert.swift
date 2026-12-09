public struct PerformanceAlert: Sendable, Equatable {
    public let stage: PerformanceStage
    public let level: PerformanceLevel

    public init(stage: PerformanceStage, level: PerformanceLevel) {
        self.stage = stage
        self.level = level
    }
}
