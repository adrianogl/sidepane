public struct AudioJitterBuffer<Frame: Sendable>: Sendable {
    public let minimumDepth: Int
    public let maximumDepth: Int
    public private(set) var targetDepth: Int
    public let catchUpMarginFrames: Int
    public let catchUpAfterFrames: Int
    public let relaxAfterFrames: Int
    public private(set) var stats = AudioJitterStats()
    private var frames: [UInt32: Frame] = [:]
    private var nextSequence: UInt32?
    private var consecutiveMisses = 0
    private var framesSinceUnderrun = 0
    private var framesAboveTarget = 0

    public var isBuffering: Bool { nextSequence == nil }
    public var depth: Int { frames.count }

    public init(
        targetDepth: Int = AudioJitterConstants.defaultTargetDepthFrames,
        minimumDepth: Int = AudioJitterConstants.defaultMinimumDepthFrames,
        maximumDepth: Int = AudioJitterConstants.defaultMaximumDepthFrames,
        catchUpMarginFrames: Int = AudioJitterConstants.catchUpMarginFrames,
        catchUpAfterFrames: Int = AudioJitterConstants.catchUpAfterFrames,
        relaxAfterFrames: Int = AudioJitterConstants.relaxAfterFrames
    ) {
        self.catchUpMarginFrames = catchUpMarginFrames
        self.catchUpAfterFrames = catchUpAfterFrames
        self.relaxAfterFrames = relaxAfterFrames
        self.minimumDepth = minimumDepth
        self.maximumDepth = maximumDepth
        self.targetDepth = min(max(targetDepth, minimumDepth), maximumDepth)
    }

    public mutating func insert(_ frame: Frame, sequence: UInt32) -> AudioInsertResult {
        stats.received += 1
        var result = AudioInsertResult.accepted
        if let next = nextSequence {
            if Self.isBefore(sequence, next) {
                stats.late += 1
                return .late
            }
            if sequence &- next >= AudioJitterConstants.resyncDistanceFrames {
                frames.removeAll()
                nextSequence = nil
                result = .resynced
            }
        }
        guard frames[sequence] == nil else { return .duplicate }
        frames[sequence] = frame
        while frames.count > maximumDepth * 2, let oldest = oldestSequence {
            frames[oldest] = nil
            stats.skipped += 1
        }
        return result
    }

    public mutating func next() -> AudioJitterOutput<Frame> {
        guard let sequence = nextSequence ?? startSequence() else { return .waiting }
        let playing = skipIfTooDeep(from: sequence)
        nextSequence = playing &+ 1
        if let frame = frames.removeValue(forKey: playing) {
            consecutiveMisses = 0
            relaxTarget()
            return .frame(frame)
        }
        return miss()
    }

    private mutating func startSequence() -> UInt32? {
        guard frames.count >= targetDepth, let oldest = oldestSequence else { return nil }
        consecutiveMisses = 0
        framesAboveTarget = 0
        return oldest
    }

    private mutating func skipIfTooDeep(from sequence: UInt32) -> UInt32 {
        guard frames.count > targetDepth + catchUpMarginFrames else {
            framesAboveTarget = 0
            return sequence
        }
        framesAboveTarget += 1
        guard framesAboveTarget >= catchUpAfterFrames else { return sequence }
        framesAboveTarget = 0
        frames[sequence] = nil
        stats.skipped += 1
        return sequence &+ 1
    }

    private mutating func relaxTarget() {
        framesSinceUnderrun += 1
        guard framesSinceUnderrun >= relaxAfterFrames else { return }
        framesSinceUnderrun = 0
        targetDepth = max(minimumDepth, targetDepth - 1)
    }

    private mutating func miss() -> AudioJitterOutput<Frame> {
        consecutiveMisses += 1
        stats.concealed += 1
        framesSinceUnderrun = 0
        if frames.isEmpty, consecutiveMisses == 1 {
            stats.underruns += 1
            targetDepth = min(maximumDepth, targetDepth + 1)
        }
        if consecutiveMisses > AudioJitterConstants.maxConcealedFrames {
            consecutiveMisses = 0
            nextSequence = frames.isEmpty ? nil : oldestSequence
        }
        return .missing
    }

    private var oldestSequence: UInt32? {
        guard let first = frames.keys.first else { return nil }
        return frames.keys.reduce(first) { Self.isBefore($1, $0) ? $1 : $0 }
    }

    public static func isBefore(_ lhs: UInt32, _ rhs: UInt32) -> Bool {
        Int32(bitPattern: lhs &- rhs) < 0
    }
}
