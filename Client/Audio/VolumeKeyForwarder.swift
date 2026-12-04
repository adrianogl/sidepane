import AVFoundation

final class VolumeKeyForwarder {
    var onStep: ((UInt16) -> Void)?
    private var observation: NSKeyValueObservation?
    private var lastVolume: Float = 0

    func start() {
        guard observation == nil else { return }
        let session = AVAudioSession.sharedInstance()
        lastVolume = session.outputVolume
        observation = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let volume = change.newValue else { return }
            DispatchQueue.main.async { self?.volumeChanged(to: volume) }
        }
    }

    func stop() {
        observation?.invalidate()
        observation = nil
    }

    private func volumeChanged(to volume: Float) {
        defer { lastVolume = volume }
        guard volume != lastVolume else { return }
        onStep?(volume > lastVolume ? AudioConstants.volumeUpUsage : AudioConstants.volumeDownUsage)
    }
}
