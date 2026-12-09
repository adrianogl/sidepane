public enum PerformanceConstants {
    public static let frameBudgetMilliseconds = 1000.0 / 60
    static let criticalFrameMilliseconds = 1000.0 / 30
    public static let warningEncodeMilliseconds = 2 * 1000.0 / 60
    static let criticalEncodeMilliseconds = 50.0
    public static let warningCPUPercent: Float = 85
    static let criticalCPUPercent: Float = 95
    static let frameRateShortfall: Float = 5
    static let warningSkipShare = 0.02
    static let criticalSkipShare = 0.10
    public static let warningLossPercent = 1.0
    static let criticalLossPercent = 5.0
    public static let warningRetransmitPercent = 5.0
    static let criticalRetransmitPercent = 20.0
    static let warningSendDropsPerSecond = 1.0
    static let warningDroppedPerSecond = 1.0
    static let criticalDroppedPerSecond = 5.0
    public static let fullFrameRate: UInt8 = 60
    static let culpritOrder: [PerformanceStage] = [.network, .mac, .device]
    public static let alertDelayNanoseconds: UInt64 = 3_000_000_000
}
