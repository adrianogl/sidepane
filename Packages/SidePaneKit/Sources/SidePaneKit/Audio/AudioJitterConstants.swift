public enum AudioJitterConstants {
    public static let defaultTargetDepthFrames = 4
    public static let defaultMinimumDepthFrames = 2
    public static let defaultMaximumDepthFrames = 10
    static let catchUpMarginFrames = 3
    static let catchUpAfterFrames = 100
    static let relaxAfterFrames = 500
    static let maxConcealedFrames = 5
    static let resyncDistanceFrames: UInt32 = 50
}
