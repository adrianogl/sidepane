import AVFoundation
import CoreAudio
import Foundation
import SidePaneKit

final class MicPlayer: @unchecked Sendable {
    private let queue = DispatchQueue(label: MicConstants.playerQueueLabel, qos: .userInteractive)
    private let engine = AVAudioEngine()
    private let sourceNode: AVAudioSourceNode
    private let format: AVAudioFormat
    private let onFailure: (MicOffReason) -> Void
    private var observer: NSObjectProtocol?
    private var isStopped = false
    private var outputLatencyMilliseconds = 0.0

    var outputLatency: Double {
        queue.sync { outputLatencyMilliseconds }
    }

    init(playout: MicPlayout, onFailure: @escaping (MicOffReason) -> Void) throws {
        guard let format = AVAudioFormat(
            standardFormatWithSampleRate: Double(WireConstants.audioSampleRate),
            channels: AVAudioChannelCount(MicConstants.outputChannelCount)
        ) else { throw MicError.formatUnavailable }
        self.format = format
        self.onFailure = onFailure
        sourceNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            playout.render(frameCount: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
    }

    func start() throws {
        try queue.sync {
            try bind()
            engine.attach(sourceNode)
            engine.connect(sourceNode, to: engine.mainMixerNode, format: format)
            engine.connect(engine.mainMixerNode, to: engine.outputNode, format: nil)
            engine.prepare()
            try engine.start()
            observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
                self?.queue.async { self?.rebind() }
            }
        }
    }

    func stop() {
        queue.sync {
            isStopped = true
            if let observer {
                NotificationCenter.default.removeObserver(observer)
            }
            observer = nil
            engine.stop()
        }
    }

    private func bind() throws {
        guard let device = AudioDevices.device(withUID: MicConstants.blackHoleUID) else { throw MicError.blackHoleMissing }
        do {
            try engine.outputNode.auAudioUnit.setDeviceID(device)
        } catch {
            NSLog("SidePane: mic output could not use BlackHole: %@", String(describing: error))
            throw MicError.outputUnavailable
        }
        if !AudioDevices.setOutputUInt32(kAudioDevicePropertyBufferFrameSize, of: device, to: MicConstants.outputBufferFrames) {
            NSLog("SidePane: mic output kept the BlackHole buffer size")
        }
        outputLatencyMilliseconds = Self.outputLatency(of: device)
        NSLog("SidePane: mic output on BlackHole device=%u output_latency_ms=%.1f", device, outputLatencyMilliseconds)
    }

    private func rebind() {
        guard !isStopped else { return }
        engine.stop()
        do {
            try bind()
            engine.connect(engine.mainMixerNode, to: engine.outputNode, format: nil)
            engine.prepare()
            try engine.start()
            NSLog("SidePane: mic output rebound after configuration change")
        } catch MicError.blackHoleMissing {
            NSLog("SidePane: mic output lost BlackHole")
            isStopped = true
            onFailure(.blackHoleMissing)
        } catch {
            NSLog("SidePane: mic output rebind failed: %@", String(describing: error))
            isStopped = true
            onFailure(.outputFailed)
        }
    }

    private static func outputLatency(of device: AudioObjectID) -> Double {
        let sampleRate = AudioDevices.nominalSampleRate(of: device) ?? Double(WireConstants.audioSampleRate)
        let frames = [kAudioDevicePropertyLatency, kAudioDevicePropertySafetyOffset, kAudioDevicePropertyBufferFrameSize]
            .compactMap { AudioDevices.outputUInt32($0, of: device) }
            .reduce(0) { $0 + Double($1) }
        return frames / sampleRate * MicConstants.millisecondsPerSecond
    }
}
