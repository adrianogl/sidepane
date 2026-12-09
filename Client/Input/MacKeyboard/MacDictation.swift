import AVFoundation
import SidePaneKit
import Speech

final class MacDictation {
    var onTranscript: ((String) -> Void)?
    var onStop: (() -> Void)?
    var onLevel: ((Float) -> Void)?
    private(set) var isRunning = false
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func start(languageCode: String?) {
        guard !isRunning else { return }
        isRunning = true
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            AVAudioApplication.requestRecordPermission { granted in
                DispatchQueue.main.async {
                    guard let self, self.isRunning else { return }
                    guard status == .authorized, granted else {
                        EventLog.write("dictation not authorized speech=\(status.rawValue) mic=\(granted)")
                        self.finish()
                        return
                    }
                    self.begin(languageCode: languageCode)
                }
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        if task == nil {
            finish()
        }
    }

    private func begin(languageCode: String?) {
        let locale = Locale(identifier: (languageCode ?? Locale.preferredLanguages.first ?? "pt-BR").replacingOccurrences(of: "_", with: "-"))
        guard let recognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer(), recognizer.isAvailable else {
            EventLog.write("dictation recognizer unavailable for \(locale.identifier)")
            finish()
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            if session.category != .playAndRecord {
                try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
            }
            try session.setActive(true)
        } catch {
            EventLog.write("dictation audio session failed: \(error.localizedDescription)")
            finish()
            return
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            finish()
            return
        }
        let onLevel = onLevel
        input.installTap(onBus: 0, bufferSize: MacKeyboardConstants.dictationBufferSize, format: format) { buffer, _ in
            request.append(buffer)
            guard let samples = buffer.floatChannelData?[0] else { return }
            let level = AudioLevel.normalized(samples, count: Int(buffer.frameLength))
            DispatchQueue.main.async { onLevel?(level) }
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            EventLog.write("dictation engine failed: \(error.localizedDescription)")
            input.removeTap(onBus: 0)
            finish()
            return
        }
        self.engine = engine
        self.request = request
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.onTranscript?(result.bestTranscription.formattedString)
                }
                if error != nil || result?.isFinal == true {
                    self.finish()
                }
            }
        }
    }

    private func finish() {
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        request = nil
        task = nil
        guard isRunning else { return }
        isRunning = false
        onStop?()
    }
}
