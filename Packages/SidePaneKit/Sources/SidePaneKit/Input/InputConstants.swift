enum InputConstants {
    static let slopPoints = 6.0
    static let longPressNanoseconds: UInt64 = 500_000_000
    static let secondFingerWindowNanoseconds: UInt64 = 100_000_000
    static let swipeTouchCount = 3
    static let ignoredTouchCount = 4
    static let twoFingerSlopPoints = 8.0
    static let pinchMinScaleChange = 0.06
    static let rotationMinDegrees = 12.0
    static let swipeMinPoints = 60.0
    static let swipeAxisRatio = 1.5
    static let degreesPerRadian = 180.0 / Double.pi
    static let nanosecondsPerSecond = 1_000_000_000.0
    static let nanosecondsPerMillisecond = 1_000_000.0
    static let momentumMaxSampleGapNanoseconds: UInt64 = 100_000_000
    static let momentumMinSampleIntervalSeconds = 0.001
    static let momentumVelocitySmoothing = 0.5
    static let momentumMinSpeed = 60.0
    static let momentumStopSpeed = 15.0
    static let momentumMaxSpeed = 8000.0
    static let momentumDecayPerMillisecond = 0.997
    static let doubleClickSlopPoints = 12.0
    static let scrollPacerTimeConstantNanoseconds = 16_000_000.0
    static let scrollPacerSnapPixels = 2.0
}
