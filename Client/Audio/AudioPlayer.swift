import AVFoundation
import Foundation
import SidePaneKit

final class AudioPlayer {
    private let engine = AVAudioEngine()
    private let sourceNode: AVAudioSourceNode
    private var observers: [NSObjectProtocol] = []

    init(playout: AudioPlayout) throws {
        guard let format = AVAudioFormat(
            standardFormatWithSampleRate: Double(WireConstants.audioSampleRate),
            channels: AVAudioChannelCount(WireConstants.audioChannelCount)
        ) else { throw AudioError.formatUnavailable }
        sourceNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            playout.render(frameCount: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
        engine.attach(sourceNode)
        engine.connect(sourceNode, to: engine.mainMixerNode, format: format)
    }

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setPreferredIOBufferDuration(AudioConstants.ioBufferDuration)
        try session.setActive(true)
        engine.prepare()
        try engine.start()
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
                self?.resume(reason: "configuration change")
            },
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: nil) { [weak self] notification in
                guard let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      AVAudioSession.InterruptionType(rawValue: rawType) == .ended else { return }
                self?.resume(reason: "interruption ended")
            },
        ]
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func resume(reason: String) {
        guard !engine.isRunning else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            EventLog.write("audio engine restarted after \(reason)")
        } catch {
            EventLog.write("audio engine restart failed after \(reason): \(error)")
        }
    }
}
