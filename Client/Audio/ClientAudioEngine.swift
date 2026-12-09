import AVFoundation
import Foundation

final class ClientAudioEngine: @unchecked Sendable {
    static let shared = ClientAudioEngine()

    private let queue = DispatchQueue(label: AudioConstants.engineQueueLabel, qos: .userInteractive)
    private var engine: AVAudioEngine?
    private var engineUsesInput = false
    private var engineCaptureFormat: AVAudioFormat?
    private var playback: AVAudioSourceNode?
    private var capture: AVAudioSinkNode?
    private var onCaptureFormat: ((AVAudioFormat, TimeInterval) throws -> Void)?
    private var onCaptureFailure: (@Sendable () -> Void)?
    private var engineObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var routeObserver: NSObjectProtocol?
    private var retryAttempts = 0
    private var retryGeneration = 0

    func setPlayback(_ node: AVAudioSourceNode?) throws {
        try queue.sync {
            playback = node
            do {
                try reconfigure(reason: node == nil ? "playback off" : "playback on")
            } catch {
                playback = nil
                try? reconfigure(reason: "playback failed")
                throw error
            }
        }
    }

    func removePlayback(_ node: AVAudioSourceNode) {
        queue.sync {
            guard playback === node else { return }
            playback = nil
            try? reconfigure(reason: "playback off")
        }
    }

    func setCapture(
        _ sink: AVAudioSinkNode,
        onFormat: @escaping (AVAudioFormat, TimeInterval) throws -> Void,
        onFailure: @escaping @Sendable () -> Void
    ) throws {
        try queue.sync {
            capture = sink
            onCaptureFormat = onFormat
            onCaptureFailure = onFailure
            do {
                try reconfigure(reason: "mic on")
            } catch {
                clearCapture()
                try? reconfigure(reason: "mic failed")
                throw error
            }
        }
    }

    func selectInput(uid: String) {
        queue.async {
            MicInputs.save(uid: uid)
            guard self.capture != nil else { return }
            MicInputs.applyPreferred(to: AVAudioSession.sharedInstance())
        }
    }

    func removeCapture(_ sink: AVAudioSinkNode) {
        queue.sync {
            guard capture === sink else { return }
            clearCapture()
            try? reconfigure(reason: "mic off")
        }
    }

    private func clearCapture() {
        capture = nil
        onCaptureFormat = nil
        onCaptureFailure = nil
    }

    private func reconfigure(reason: String) throws {
        let startedAt = DispatchTime.now().uptimeNanoseconds
        retryGeneration += 1
        tearDownEngine()
        let session = AVAudioSession.sharedInstance()
        updateSessionObserver(session)
        guard playback != nil || capture != nil else {
            retryAttempts = 0
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            EventLog.write("audio engine stopped (\(reason))")
            return
        }
        let engine = AVAudioEngine()
        var captureFormat: AVAudioFormat?
        if let capture {
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP, .allowBluetoothHFP])
            try? session.setPreferredIOBufferDuration(AudioConstants.ioBufferDuration)
            try session.setActive(true)
            MicInputs.applyPreferred(to: session)
            let input = engine.inputNode
            try input.setVoiceProcessingEnabled(true)
            input.voiceProcessingOtherAudioDuckingConfiguration = AVAudioVoiceProcessingOtherAudioDuckingConfiguration(
                enableAdvancedDucking: false,
                duckingLevel: .min
            )
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                tearDown(engine, usesInput: true)
                throw AudioError.formatUnavailable
            }
            engine.attach(capture)
            engine.connect(input, to: capture, format: format)
            captureFormat = format
        } else {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? session.setPreferredIOBufferDuration(AudioConstants.ioBufferDuration)
            try session.setActive(true)
        }
        if let playback {
            engine.attach(playback)
            engine.connect(playback, to: engine.mainMixerNode, format: playback.outputFormat(forBus: 0))
        } else {
            _ = engine.mainMixerNode
        }
        do {
            if let captureFormat {
                try onCaptureFormat?(captureFormat, session.inputLatency)
            }
            engine.prepare()
            try engine.start()
        } catch {
            tearDown(engine, usesInput: capture != nil)
            throw error
        }
        self.engine = engine
        engineUsesInput = capture != nil
        engineCaptureFormat = captureFormat
        retryAttempts = 0
        engineObserver = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
            self?.queue.async { self?.configurationChanged(engine) }
        }
        let elapsed = (DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000
        let input = captureFormat.map { " input_hz=\(Int($0.sampleRate))" } ?? ""
        EventLog.write("audio engine started (\(reason)) voice_processing=\(capture != nil)\(input) io_buffer_ms=\(Int(session.ioBufferDuration * 1_000)) switch_ms=\(elapsed)")
    }

    private func updateSessionObserver(_ session: AVAudioSession) {
        updateRouteObserver(session)
        let isNeeded = playback != nil || capture != nil
        if !isNeeded, let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
            self.interruptionObserver = nil
        }
        guard isNeeded, interruptionObserver == nil else { return }
        interruptionObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: nil) { [weak self] notification in
            guard let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: rawType) == .ended else { return }
            self?.queue.async {
                guard let self, self.engine?.isRunning != true else { return }
                self.resume(reason: "interruption ended")
            }
        }
    }

    private func updateRouteObserver(_ session: AVAudioSession) {
        let isNeeded = capture != nil
        if !isNeeded, let routeObserver {
            NotificationCenter.default.removeObserver(routeObserver)
            self.routeObserver = nil
        }
        guard isNeeded, routeObserver == nil else { return }
        routeObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: nil) { [weak self] notification in
            guard let rawReason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason),
                  reason == .newDeviceAvailable || reason == .oldDeviceUnavailable
            else { return }
            self?.queue.async {
                guard let self, self.capture != nil, self.engine != nil else { return }
                MicInputs.applyPreferred(to: session)
            }
        }
    }

    private func configurationChanged(_ changed: AVAudioEngine) {
        guard let engine, engine === changed else { return }
        if engineUsesInput {
            let format = engine.inputNode.outputFormat(forBus: 0)
            guard let engineCaptureFormat, format.sampleRate == engineCaptureFormat.sampleRate, format.channelCount == engineCaptureFormat.channelCount else {
                resume(reason: "input format change")
                return
            }
        }
        guard !engine.isRunning else { return }
        do {
            engine.prepare()
            try engine.start()
            EventLog.write("audio engine restarted after configuration change")
        } catch {
            resume(reason: "configuration change")
        }
    }

    private func resume(reason: String) {
        guard playback != nil || capture != nil else { return }
        do {
            try reconfigure(reason: reason)
        } catch {
            EventLog.write("audio engine restart failed after \(reason): \(error)")
            if capture != nil, let onCaptureFailure {
                clearCapture()
                onCaptureFailure()
                do {
                    try reconfigure(reason: "mic failed")
                    return
                } catch {
                    EventLog.write("audio engine restart failed after mic failure: \(error)")
                }
            }
            scheduleRetry(reason: reason)
        }
    }

    private func scheduleRetry(reason: String) {
        guard playback != nil || capture != nil, retryAttempts < AudioConstants.engineRetryAttempts else { return }
        retryAttempts += 1
        let generation = retryGeneration
        queue.asyncAfter(deadline: .now() + AudioConstants.engineRetryDelay) { [weak self] in
            guard let self, self.retryGeneration == generation, self.engine == nil else { return }
            self.resume(reason: "retry \(self.retryAttempts) after \(reason)")
        }
    }

    private func tearDownEngine() {
        if let engineObserver {
            NotificationCenter.default.removeObserver(engineObserver)
        }
        engineObserver = nil
        guard let engine else { return }
        self.engine = nil
        tearDown(engine, usesInput: engineUsesInput)
        engineUsesInput = false
        engineCaptureFormat = nil
    }

    private func tearDown(_ engine: AVAudioEngine, usesInput: Bool) {
        engine.stop()
        for node in engine.attachedNodes where node is AVAudioSourceNode || node is AVAudioSinkNode {
            engine.detach(node)
        }
        guard usesInput, engine.inputNode.isVoiceProcessingEnabled else { return }
        try? engine.inputNode.setVoiceProcessingEnabled(false)
    }
}
