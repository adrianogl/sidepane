import AVFoundation
import Foundation
import SidePaneKit

final class MicStreamer: @unchecked Sendable {
    private let queue = DispatchQueue(label: MicConstants.queueLabel, qos: .userInteractive)
    private let sender: MicSender
    private let clock: SharedClock
    private let capture = MicCapture()
    private let encoder: MicEncoder
    private let onFailure: @Sendable () -> Void
    private var slicer = AudioFrameSlicer()
    private var drainTimer: DispatchSourceTimer?
    private var statsTimer: DispatchSourceTimer?
    private var encodedBytes = 0
    private var encodedFrames = 0
    private(set) var port: UInt16 = 0

    init(sender: MicSender, clock: SharedClock, onFailure: @escaping @Sendable () -> Void) throws {
        self.sender = sender
        self.clock = clock
        self.onFailure = onFailure
        encoder = try MicEncoder()
    }

    func start(port: UInt16) throws {
        try sender.start(port: port, onFailure: onFailure)
        do {
            try ClientAudioEngine.shared.setCapture(
                capture.sink,
                onFormat: { [weak self] format, latency in try self?.inputChanged(format: format, latency: latency) },
                onFailure: onFailure
            )
            queue.sync { startTimers() }
        } catch {
            stop()
            throw error
        }
        self.port = port
    }

    func retarget(port: UInt16) throws {
        try sender.start(port: port, onFailure: onFailure)
        self.port = port
    }

    func stop() {
        queue.sync {
            drainTimer?.cancel()
            drainTimer = nil
            statsTimer?.cancel()
            statsTimer = nil
            slicer.reset()
        }
        ClientAudioEngine.shared.removeCapture(capture.sink)
        sender.stop()
        MicLevelMeter.shared.reset()
    }

    private func inputChanged(format: AVAudioFormat, latency: TimeInterval) throws {
        try queue.sync {
            try capture.configure(inputFormat: format, inputLatency: latency)
            slicer.reset()
        }
        EventLog.write("mic capture format \(format.sampleRate) Hz \(format.channelCount) ch input_latency_ms=\(Int(latency * 1_000))")
    }

    private func startTimers() {
        let drain = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        drain.schedule(deadline: .now() + MicConstants.drainInterval, repeating: MicConstants.drainInterval, leeway: MicConstants.drainLeeway)
        drain.setEventHandler { [weak self] in self?.drain() }
        drain.resume()
        drainTimer = drain
        let stats = DispatchSource.makeTimerSource(queue: queue)
        stats.schedule(deadline: .now() + MicConstants.statsInterval, repeating: MicConstants.statsInterval)
        stats.setEventHandler { [weak self] in self?.logStats() }
        stats.resume()
        statsTimer = stats
    }

    private func drain() {
        guard let chunk = capture.drain() else { return }
        MicLevelMeter.shared.record(chunk.samples)
        for frame in slicer.append(chunk.samples, timestamp: chunk.timestamp) {
            guard let payload = encoder.encode(frame.samples) else { continue }
            encodedBytes += payload.count
            encodedFrames += 1
            sender.send(payload, captureTimestamp: clock.clientToHost(frame.timestamp) ?? 0)
        }
    }

    private func logStats() {
        let sent = sender.takeStats()
        let capture = capture.takeStats()
        let seconds = MicConstants.statsIntervalSeconds
        let packetsPerSecond = Double(sent.packets) / seconds
        let kbps = Double(sent.bytes) * MicConstants.bitsPerByte / seconds / MicConstants.bitsPerKilobit
        let bufferMs = Double(slicer.pendingCount) / MicConstants.samplesPerMillisecond
        let opusBytes = encodedFrames > 0 ? encodedBytes / encodedFrames : 0
        NSLog(
            "SidePane: %@",
            "mic sent packets/s=\(String(format: "%.1f", packetsPerSecond)) kbps=\(String(format: "%.1f", kbps)) capture_buffer_ms=\(String(format: "%.1f", bufferMs)) block_frames=\(capture.largestBlock) dropped=\(capture.droppedSamples) opus_bytes=\(opusBytes)"
        )
        encodedBytes = 0
        encodedFrames = 0
    }
}
