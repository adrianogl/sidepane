import Testing
@testable import SidePaneKit

private func host(
    fps: Float = 60,
    target: UInt8 = 60,
    encodeMicros: UInt32 = 10_000,
    skips: Float = 0,
    retransmit: Float = 0,
    sendDrops: Float = 0,
    cpu: Float = 20,
    pressure: MacMemoryPressure = .normal
) -> HostStreamStats {
    HostStreamStats(
        framesPerSecond: fps,
        targetFrameRate: target,
        targetBitRate: 40_000_000,
        encodeP50Micros: encodeMicros,
        encodeP95Micros: encodeMicros,
        encoderSkipsPerSecond: skips,
        retransmitPercent: retransmit,
        sendDropsPerSecond: sendDrops,
        macCPUPercent: cpu,
        memoryUsedBytes: 8 << 30,
        memoryTotalBytes: 24 << 30,
        memoryPressure: pressure
    )
}

private func sample(
    host: HostStreamStats? = host(),
    hasVideo: Bool = true,
    loss: Double = 0,
    decode: Double? = 4,
    display: Double? = 6,
    dropped: Double = 0
) -> PerformanceSample {
    PerformanceSample(host: host, hasVideo: hasVideo, lossPercent: loss, decodeP95Milliseconds: decode, displayP95Milliseconds: display, droppedFramesPerSecond: dropped)
}

@Test func healthyStreamHasNoCulprit() {
    let diagnosis = PerformanceDiagnosis(sample())
    #expect(diagnosis == .idle)
    #expect(diagnosis.culprit == nil)
}

@Test func withoutVideoNothingIsBlamed() {
    #expect(PerformanceDiagnosis(sample(hasVideo: false, loss: 50)).culprit == nil)
}

@Test func slowEncoderBlamesMac() {
    let diagnosis = PerformanceDiagnosis(sample(host: host(fps: 36, encodeMicros: 27_000, skips: 20)))
    #expect(diagnosis.mac == .critical)
    #expect(diagnosis.culprit == .mac)
}

@Test func encodeSlowerThanFrameButPipelinedIsFine() {
    #expect(PerformanceDiagnosis(sample(host: host(fps: 40, encodeMicros: 22_000))).mac == .good)
}

@Test func alertDoesNotReuseStaleChallenger() {
    var tracker = PerformanceAlertTracker(delayNanoseconds: 3)
    let slowNetwork = PerformanceDiagnosis(mac: .good, network: .critical, device: .good)
    let slowDevice = PerformanceDiagnosis(mac: .good, network: .good, device: .critical)
    tracker.record(slowNetwork, at: 0)
    tracker.record(slowNetwork, at: 3)
    tracker.record(slowDevice, at: 4)
    tracker.record(slowNetwork, at: 6)
    #expect(tracker.record(slowDevice, at: 8)?.stage == .network)
    #expect(tracker.record(slowDevice, at: 11)?.stage == .device)
}

@Test func encoderBusyWithShortEncodeIsWarning() {
    #expect(PerformanceDiagnosis(sample(host: host(fps: 57, skips: 3))).mac == .warning)
}

@Test func packetLossBlamesNetwork() {
    let diagnosis = PerformanceDiagnosis(sample(host: host(retransmit: 31), loss: 18))
    #expect(diagnosis.network == .critical)
    #expect(diagnosis.culprit == .network)
}

@Test func degradedFrameRateKeepsNetworkWarning() {
    #expect(PerformanceDiagnosis(sample(host: host(fps: 30, target: 30))).network == .warning)
}

@Test func slowDecodeBlamesDevice() {
    let diagnosis = PerformanceDiagnosis(sample(decode: 19, display: 24, dropped: 11))
    #expect(diagnosis.device == .critical)
    #expect(diagnosis.culprit == .device)
}

@Test func tieFavorsNetworkThenMac() {
    let diagnosis = PerformanceDiagnosis(sample(host: host(encodeMicros: 40_000, retransmit: 6), decode: 20))
    #expect(diagnosis.mac == .warning)
    #expect(diagnosis.network == .warning)
    #expect(diagnosis.device == .warning)
    #expect(diagnosis.culprit == .network)
}

@Test func missingHostStatsLeavesMacGood() {
    #expect(PerformanceDiagnosis(sample(host: nil, loss: 2)).mac == .good)
}

@Test func alertWaitsForPersistentCulprit() {
    var tracker = PerformanceAlertTracker(delayNanoseconds: 3)
    let slowNetwork = PerformanceDiagnosis(mac: .good, network: .critical, device: .good)
    #expect(tracker.record(slowNetwork, at: 0) == nil)
    #expect(tracker.record(slowNetwork, at: 2) == nil)
    #expect(tracker.record(slowNetwork, at: 3) == PerformanceAlert(stage: .network, level: .critical))
}

@Test func alertClearsOnlyAfterSustainedRecovery() {
    var tracker = PerformanceAlertTracker(delayNanoseconds: 3)
    let slowMac = PerformanceDiagnosis(mac: .warning, network: .good, device: .good)
    tracker.record(slowMac, at: 0)
    tracker.record(slowMac, at: 3)
    #expect(tracker.record(.idle, at: 4)?.stage == .mac)
    #expect(tracker.record(slowMac, at: 5)?.stage == .mac)
    #expect(tracker.record(.idle, at: 6)?.stage == .mac)
    #expect(tracker.record(.idle, at: 9) == nil)
}

@Test func alertFollowsLevelOfSameStage() {
    var tracker = PerformanceAlertTracker(delayNanoseconds: 0)
    tracker.record(PerformanceDiagnosis(mac: .good, network: .warning, device: .good), at: 0)
    #expect(tracker.record(PerformanceDiagnosis(mac: .good, network: .critical, device: .good), at: 1)?.level == .critical)
}

@Test func alertSwitchesStageOnlyAfterDelay() {
    var tracker = PerformanceAlertTracker(delayNanoseconds: 3)
    let slowNetwork = PerformanceDiagnosis(mac: .good, network: .critical, device: .good)
    let slowDevice = PerformanceDiagnosis(mac: .good, network: .good, device: .critical)
    tracker.record(slowNetwork, at: 0)
    tracker.record(slowNetwork, at: 3)
    #expect(tracker.record(slowDevice, at: 4)?.stage == .network)
    #expect(tracker.record(slowDevice, at: 7)?.stage == .device)
}

@Test func hostStatsRoundTrip() throws {
    let message = ControlMessage.hostStats(host(fps: 42.5, target: 30, encodeMicros: 12_345, skips: 1.5, retransmit: 7.25, sendDrops: 0.5))
    #expect(try ControlMessage(decoding: message.encoded()) == message)
    #expect(message.encoded().first == 35)
}

@Test func highMacCPUBlamesTheMacWhenTheStreamSuffers() {
    let warning = PerformanceDiagnosis(sample(host: host(fps: 48, cpu: 88)))
    #expect(warning.mac == .warning)
    #expect(warning.culprit == .mac)
    #expect(PerformanceDiagnosis(sample(host: host(fps: 40, cpu: 97))).mac == .critical)
    #expect(PerformanceDiagnosis.macCause(host(fps: 40, cpu: 97)) == .cpu)
}

@Test func highMacCPUWithSmoothStreamIsFine() {
    #expect(PerformanceDiagnosis(sample(host: host(fps: 59, cpu: 97))).mac == .good)
}

@Test func memoryPressureBlamesTheMac() {
    #expect(PerformanceDiagnosis(sample(host: host(pressure: .warning))).mac == .warning)
    #expect(PerformanceDiagnosis(sample(host: host(pressure: .critical))).mac == .critical)
    #expect(PerformanceDiagnosis.macCause(host(fps: 40, cpu: 90, pressure: .critical)) == .memory)
}

@Test func slowEncoderStaysTheCauseWhenItIsTheWorst() {
    #expect(PerformanceDiagnosis.macCause(host(fps: 40, encodeMicros: 60_000, cpu: 88)) == .encoder)
    #expect(PerformanceDiagnosis.macCause(host()) == .encoder)
}
