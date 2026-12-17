import CoreGraphics
import CoreMedia
import CryptoKit
import Foundation
import Network
import SidePaneKit

final class AudioStreamer: @unchecked Sendable {
    private let queue = DispatchQueue(label: AudioConstants.queueLabel, qos: .userInteractive)
    private let host: NWEndpoint.Host
    private let controlPath: NWPath?
    private let preferredDisplayID: @Sendable () -> CGDirectDisplayID?
    private let onFailure: () -> Void
    private let lifecycleLock = NSLock()
    private var lifecycle: Task<Void, Never>?
    private var capturer: SystemAudioCapturer?
    private var encoder: AudioEncoder?
    private var sealer: AudioDatagramSealer
    private var nextSequence: UInt32 = 0
    private var connection: NWConnection?
    private var statsTimer: DispatchSourceTimer?
    private var isActive = false
    private var restartAttempts = 0
    private var packetsSent = 0
    private var bytesSent = 0

    init(
        host: NWEndpoint.Host,
        controlPath: NWPath?,
        audioKey: SymmetricKey,
        preferredDisplayID: @escaping @Sendable () -> CGDirectDisplayID?,
        onFailure: @escaping () -> Void
    ) throws {
        self.host = host
        self.controlPath = controlPath
        self.preferredDisplayID = preferredDisplayID
        self.onFailure = onFailure
        sealer = AudioDatagramSealer(cipher: SessionCipher(key: audioKey))
        encoder = try AudioEncoder { [weak self] frame in self?.send(frame) }
        capturer = SystemAudioCapturer(
            queue: queue,
            onSamples: { [weak self] sampleBuffer in self?.capture(sampleBuffer) },
            onInterrupted: { [weak self] in self?.captureInterrupted() }
        )
    }

    func start(port: NWEndpoint.Port) {
        queue.async { [self] in
            connection?.cancel()
            let parameters = NWParameters.udp(followingControlPath: controlPath, serviceClass: .interactiveVoice)
            let connection = NWConnection(host: host, port: port, using: parameters)
            connection.stateUpdateHandler = { [weak self, weak connection] state in
                guard case let .failed(error) = state, let self, let connection else { return }
                NSLog("SidePane: audio connection failed: %@", String(describing: error))
                fail(connection)
            }
            connection.start(queue: queue)
            self.connection = connection
            encoder?.reset()
            restartAttempts = 0
            startStatsTimer()
            guard !isActive else { return }
            isActive = true
            enqueueCaptureStart(after: nil)
        }
    }

    func stop() {
        queue.async { [self] in
            guard isActive else { return }
            isActive = false
            connection?.cancel()
            connection = nil
            statsTimer?.cancel()
            statsTimer = nil
            encoder?.reset()
            let capturer = capturer
            enqueue { await capturer?.stop() }
        }
    }

    func restartCapture() {
        queue.async { [self] in
            guard isActive else { return }
            NSLog("SidePane: restarting system audio capture after display change")
            restartAttempts = 0
            let capturer = capturer
            enqueue { await capturer?.stop() }
            enqueueCaptureStart(after: nil)
        }
    }

    private func enqueueCaptureStart(after delay: Duration?) {
        let capturer = capturer
        let displayID = preferredDisplayID()
        enqueue { [weak self] in
            if let delay {
                try? await Task.sleep(for: delay)
            }
            guard let self, self.queue.sync(execute: { self.isActive }) else { return }
            do {
                try await capturer?.start(preferredDisplayID: displayID)
            } catch {
                NSLog("SidePane: system audio capture failed: %@", String(describing: error))
                self.queue.async { self.fail(nil) }
            }
        }
    }

    private func enqueue(_ operation: @escaping @Sendable () async -> Void) {
        lifecycleLock.withLock {
            let previous = lifecycle
            lifecycle = Task {
                await previous?.value
                await operation()
            }
        }
    }

    private func capture(_ sampleBuffer: CMSampleBuffer) {
        guard isActive, connection != nil else { return }
        restartAttempts = 0
        encoder?.encode(sampleBuffer)
    }

    private func captureInterrupted() {
        guard isActive else { return }
        restartAttempts += 1
        guard restartAttempts <= AudioConstants.maxRestartAttempts else {
            fail(nil)
            return
        }
        NSLog("SidePane: restarting system audio capture, attempt %d", restartAttempts)
        enqueueCaptureStart(after: AudioConstants.restartDelay)
    }

    private func send(_ frame: EncodedAudioFrame) {
        guard let connection else { return }
        let packet = AudioPacket(sequence: nextSequence, captureTimestamp: frame.captureTimestamp, payload: frame.data)
        let datagram: Data?
        do {
            datagram = try sealer.datagram(for: packet)
        } catch {
            NSLog("SidePane: audio sealing failed: %@", String(describing: error))
            fail(nil)
            return
        }
        nextSequence &+= 1
        guard let datagram else { return }
        connection.send(content: datagram, completion: .idempotent)
        packetsSent += 1
        bytesSent += datagram.count
    }

    private func fail(_ connection: NWConnection?) {
        guard isActive, connection == nil || connection === self.connection else { return }
        stop()
        onFailure()
    }

    private func startStatsTimer() {
        guard statsTimer == nil else { return }
        packetsSent = 0
        bytesSent = 0
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + AudioConstants.statsInterval, repeating: AudioConstants.statsInterval)
        timer.setEventHandler { [weak self] in self?.logStats() }
        timer.resume()
        statsTimer = timer
    }

    private func logStats() {
        let seconds = AudioConstants.statsIntervalSeconds
        NSLog("SidePane: audio packets/s=%.1f kbps=%.1f", Double(packetsSent) / seconds, Double(bytesSent * 8) / seconds / 1000)
        packetsSent = 0
        bytesSent = 0
    }
}
