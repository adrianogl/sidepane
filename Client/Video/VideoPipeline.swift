import AVFoundation
import Foundation
import SidePaneKit

final class VideoPipeline {
    let queue = DispatchQueue(label: VideoConstants.queueLabel, qos: .userInteractive)
    private let decoder: VideoDecoder
    private let telemetry = VideoTelemetry()
    private let clock: SharedClock
    private var opener: VideoDatagramOpener?
    private var sessionID: ObjectIdentifier?
    private var onKeyframeRequest: (() -> Void)?
    private var onLossReport: ((UInt32, UInt32) -> Void)?
    private var onNack: ((UInt32, [UInt16]) -> Void)?
    private var lossCounter = LossCounter()
    private var keyframeRequestGate = KeyframeRequestGate()
    private var expiryTimer: DispatchSourceTimer?
    private var telemetryTimer: DispatchSourceTimer?
    private var lossReportTimer: DispatchSourceTimer?
    private var snapshotTimer: DispatchSourceTimer?
    private var publishesSnapshots = false
    private var awaitedFrameSize: CGSize?
    private var onAwaitedFrame: (() -> Void)?
    var onSnapshot: (@Sendable (TelemetrySnapshot) -> Void)?

    init(renderer: AVSampleBufferVideoRenderer, clock: SharedClock) {
        self.clock = clock
        decoder = VideoDecoder(queue: queue, renderer: renderer)
        decoder.onKeyframeNeeded = { [weak self] reason in self?.requestKeyframe(reason) }
        decoder.onDisplayed = { [weak self] timing in self?.record(timing) }
        decoder.onDropped = { [weak self] in self?.telemetry.recordDropped() }
        decoder.onDiscardedForKeyframe = { [weak self] in self?.telemetry.recordDiscardedForKeyframe() }
    }

    func beginSession(
        id: ObjectIdentifier,
        opener: VideoDatagramOpener,
        onKeyframeRequest: @escaping () -> Void,
        onLossReport: @escaping (UInt32, UInt32) -> Void,
        onNack: @escaping (UInt32, [UInt16]) -> Void
    ) {
        queue.async { [self] in
            sessionID = id
            self.opener = opener
            self.onKeyframeRequest = onKeyframeRequest
            self.onLossReport = onLossReport
            self.onNack = onNack
            keyframeRequestGate = KeyframeRequestGate()
            lossCounter = LossCounter()
            decoder.prepareForNewStream()
            telemetry.reset()
            startTimers()
        }
    }

    func notifyFirstFrame(of size: CGSize, handler: @escaping () -> Void) {
        queue.async { [self] in
            awaitedFrameSize = size
            onAwaitedFrame = handler
        }
    }

    func setPublishesSnapshots(_ enabled: Bool) {
        queue.async { [self] in
            publishesSnapshots = enabled
            if enabled { publishSnapshot() }
        }
    }

    func endSession(id: ObjectIdentifier) {
        queue.async { [self] in
            guard sessionID == id else { return }
            clearSession()
        }
    }

    func stop() {
        queue.async { [self] in
            clearSession()
            decoder.reset()
        }
    }

    func ingest(_ datagram: Data) {
        guard opener != nil else { return }
        let now = ContinuousClock.now
        let receivedAt = DispatchTime.now().uptimeNanoseconds
        telemetry.recordBytes(datagram.count)
        if let events = try? opener?.ingest(datagram, now: now) {
            handle(events, receivedAt: receivedAt)
        }
    }

    private func expire(now: ContinuousClock.Instant) {
        guard let events = opener?.expire(now: now), !events.isEmpty else { return }
        handle(events, receivedAt: DispatchTime.now().uptimeNanoseconds)
    }

    private func handle(_ events: [ReassemblyEvent], receivedAt: UInt64) {
        for event in events {
            switch event {
            case let .frame(frame):
                if frame.isKeyframe { keyframeRequestGate.keyframeReceived() }
                lossCounter.recordReceived(isKeyframe: frame.isKeyframe)
                decoder.submit(frame, receivedAt: receivedAt)
            case .lost:
                telemetry.recordLost()
                lossCounter.recordLost()
                decoder.markReferenceBroken()
                requestKeyframe(.loss)
            case let .nack(frameID, fragments):
                onNack?(frameID, fragments)
            }
        }
    }

    private func requestKeyframe(_ reason: KeyframeRequestReason) {
        guard let onKeyframeRequest else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        guard keyframeRequestGate.shouldRequest(now: now, minimumInterval: reason.minimumInterval) else { return }
        telemetry.recordKeyframeRequest()
        onKeyframeRequest()
    }

    private func record(_ timing: FrameTiming) {
        telemetry.record(timing, captureInClientTime: clock.hostToClient(timing.captureTimestamp))
        if let awaitedFrameSize, awaitedFrameSize == CGSize(width: timing.pixelWidth, height: timing.pixelHeight) {
            let handler = onAwaitedFrame
            self.awaitedFrameSize = nil
            onAwaitedFrame = nil
            handler?()
        }
    }

    private func sendLossReport() {
        guard let counts = lossCounter.drain() else { return }
        onLossReport?(counts.received, counts.lost)
    }

    private func publishSnapshot() {
        onSnapshot?(telemetry.makeSnapshot())
    }

    private func clearSession() {
        sessionID = nil
        opener = nil
        onKeyframeRequest = nil
        onLossReport = nil
        onNack = nil
        expiryTimer?.cancel()
        expiryTimer = nil
        telemetryTimer?.cancel()
        telemetryTimer = nil
        lossReportTimer?.cancel()
        lossReportTimer = nil
        snapshotTimer?.cancel()
        snapshotTimer = nil
    }

    private func startTimers() {
        expiryTimer?.cancel()
        telemetryTimer?.cancel()
        lossReportTimer?.cancel()
        snapshotTimer?.cancel()
        expiryTimer = makeTimer(interval: VideoConstants.expiryInterval) { [weak self] in
            self?.expire(now: ContinuousClock.now)
        }
        telemetryTimer = makeTimer(interval: VideoConstants.telemetryInterval) { [weak self] in
            self?.telemetry.logPeriod()
        }
        lossReportTimer = makeTimer(interval: VideoConstants.lossReportInterval) { [weak self] in
            self?.sendLossReport()
        }
        snapshotTimer = makeTimer(interval: VideoConstants.snapshotInterval) { [weak self] in
            guard let self, publishesSnapshots else { return }
            publishSnapshot()
        }
    }

    private func makeTimer(interval: DispatchTimeInterval, handler: @escaping () -> Void) -> DispatchSourceTimer {
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(1))
        timer.setEventHandler(handler: handler)
        timer.resume()
        return timer
    }
}
