public struct PerformanceDiagnosis: Sendable, Equatable {
    public let mac: PerformanceLevel
    public let network: PerformanceLevel
    public let device: PerformanceLevel

    public static let idle = PerformanceDiagnosis(mac: .good, network: .good, device: .good)

    public init(mac: PerformanceLevel, network: PerformanceLevel, device: PerformanceLevel) {
        self.mac = mac
        self.network = network
        self.device = device
    }

    public init(_ sample: PerformanceSample) {
        guard sample.hasVideo else {
            self = .idle
            return
        }
        mac = sample.host.map(Self.macLevel) ?? .good
        network = Self.networkLevel(sample)
        device = Self.deviceLevel(sample)
    }

    public func level(of stage: PerformanceStage) -> PerformanceLevel {
        switch stage {
        case .mac: mac
        case .network: network
        case .device: device
        }
    }

    public var culprit: PerformanceStage? {
        let worst = PerformanceStage.allCases.map(level(of:)).max() ?? .good
        guard worst > .good else { return nil }
        return PerformanceConstants.culpritOrder.first { level(of: $0) == worst }
    }

    public static func macCause(_ host: HostStreamStats) -> MacPerformanceCause {
        let levels: [(MacPerformanceCause, PerformanceLevel)] = [(.encoder, encoderLevel(host)), (.memory, memoryLevel(host)), (.cpu, cpuLevel(host))]
        let worst = levels.map(\.1).max() ?? .good
        return levels.first { $0.1 == worst && worst > .good }?.0 ?? .encoder
    }

    private static func macLevel(_ host: HostStreamStats) -> PerformanceLevel {
        max(encoderLevel(host), cpuLevel(host), memoryLevel(host))
    }

    private static func cpuLevel(_ host: HostStreamStats) -> PerformanceLevel {
        let isStreamSuffering = host.encoderSkipsPerSecond > 0
            || host.framesPerSecond < Float(host.targetFrameRate) - PerformanceConstants.frameRateShortfall
        guard isStreamSuffering else { return .good }
        if host.macCPUPercent >= PerformanceConstants.criticalCPUPercent { return .critical }
        if host.macCPUPercent >= PerformanceConstants.warningCPUPercent { return .warning }
        return .good
    }

    private static func memoryLevel(_ host: HostStreamStats) -> PerformanceLevel {
        switch host.memoryPressure {
        case .normal: .good
        case .warning: .warning
        case .critical: .critical
        }
    }

    private static func encoderLevel(_ host: HostStreamStats) -> PerformanceLevel {
        let attempted = Double(host.framesPerSecond + host.encoderSkipsPerSecond)
        let skipShare = attempted > 0 ? Double(host.encoderSkipsPerSecond) / attempted : 0
        let encodeMilliseconds = Double(host.encodeP50Micros) / 1000
        if skipShare > PerformanceConstants.criticalSkipShare || encodeMilliseconds > PerformanceConstants.criticalEncodeMilliseconds {
            return .critical
        }
        if skipShare > PerformanceConstants.warningSkipShare || encodeMilliseconds > PerformanceConstants.warningEncodeMilliseconds {
            return .warning
        }
        return .good
    }

    private static func networkLevel(_ sample: PerformanceSample) -> PerformanceLevel {
        let retransmit = Double(sample.host?.retransmitPercent ?? 0)
        if sample.lossPercent > PerformanceConstants.criticalLossPercent || retransmit > PerformanceConstants.criticalRetransmitPercent {
            return .critical
        }
        let sendDrops = Double(sample.host?.sendDropsPerSecond ?? 0)
        let isThrottled = (sample.host?.targetFrameRate ?? PerformanceConstants.fullFrameRate) < PerformanceConstants.fullFrameRate
        if sample.lossPercent > PerformanceConstants.warningLossPercent
            || retransmit > PerformanceConstants.warningRetransmitPercent
            || sendDrops > PerformanceConstants.warningSendDropsPerSecond
            || isThrottled {
            return .warning
        }
        return .good
    }

    private static func deviceLevel(_ sample: PerformanceSample) -> PerformanceLevel {
        let slowest = max(sample.decodeP95Milliseconds ?? 0, sample.displayP95Milliseconds ?? 0)
        if slowest > PerformanceConstants.criticalFrameMilliseconds || sample.droppedFramesPerSecond > PerformanceConstants.criticalDroppedPerSecond {
            return .critical
        }
        if slowest > PerformanceConstants.frameBudgetMilliseconds || sample.droppedFramesPerSecond > PerformanceConstants.warningDroppedPerSecond {
            return .warning
        }
        return .good
    }
}
