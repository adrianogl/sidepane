struct TelemetrySnapshot: Equatable {
    var framesPerSecond: Double
    var megabitsPerSecond: Double
    var decodedFrames: Int
    var lostFrames: Int
    var droppedFrames: Int
    var droppedFramesPerSecond: Double
    var newlyLostFrames: Int
    var network: StageLatency
    var decode: StageLatency
    var display: StageLatency
    var total: StageLatency

    static let empty = TelemetrySnapshot(
        framesPerSecond: 0,
        megabitsPerSecond: 0,
        decodedFrames: 0,
        lostFrames: 0,
        droppedFrames: 0,
        droppedFramesPerSecond: 0,
        newlyLostFrames: 0,
        network: .empty,
        decode: .empty,
        display: .empty,
        total: .empty
    )

    var lossPercent: Double {
        let expected = decodedFrames + lostFrames
        guard expected > 0 else { return 0 }
        return Double(lostFrames) / Double(expected) * 100
    }
}
