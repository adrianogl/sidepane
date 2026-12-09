public struct HostStreamStats: Sendable, Equatable {
    public var framesPerSecond: Float
    public var targetFrameRate: UInt8
    public var targetBitRate: UInt32
    public var encodeP50Micros: UInt32
    public var encodeP95Micros: UInt32
    public var encoderSkipsPerSecond: Float
    public var retransmitPercent: Float
    public var sendDropsPerSecond: Float
    public var macCPUPercent: Float
    public var memoryUsedBytes: UInt64
    public var memoryTotalBytes: UInt64
    public var memoryPressure: MacMemoryPressure

    public init(
        framesPerSecond: Float,
        targetFrameRate: UInt8,
        targetBitRate: UInt32,
        encodeP50Micros: UInt32,
        encodeP95Micros: UInt32,
        encoderSkipsPerSecond: Float,
        retransmitPercent: Float,
        sendDropsPerSecond: Float,
        macCPUPercent: Float = 0,
        memoryUsedBytes: UInt64 = 0,
        memoryTotalBytes: UInt64 = 0,
        memoryPressure: MacMemoryPressure = .normal
    ) {
        self.framesPerSecond = framesPerSecond
        self.targetFrameRate = targetFrameRate
        self.targetBitRate = targetBitRate
        self.encodeP50Micros = encodeP50Micros
        self.encodeP95Micros = encodeP95Micros
        self.encoderSkipsPerSecond = encoderSkipsPerSecond
        self.retransmitPercent = retransmitPercent
        self.sendDropsPerSecond = sendDropsPerSecond
        self.macCPUPercent = macCPUPercent
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryTotalBytes = memoryTotalBytes
        self.memoryPressure = memoryPressure
    }
}
