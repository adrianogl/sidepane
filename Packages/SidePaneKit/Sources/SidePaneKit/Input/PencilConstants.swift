enum PencilConstants {
    static let pressureScale = 65535.0
    static let tiltScale = 32767.0
    static let rotationSteps = 65536.0
    static let degreesPerTurn = 360.0
    static let minMoveIntervalNanoseconds: UInt64 = 3_000_000
}
