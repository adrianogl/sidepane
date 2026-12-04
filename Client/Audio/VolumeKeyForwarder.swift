import AVFoundation
import MediaPlayer
import UIKit

final class VolumeKeyForwarder {
    var onStep: ((UInt16) -> Void)?
    private var observation: NSKeyValueObservation?
    private var volumeView: MPVolumeView?
    private var lastVolume = AudioConstants.pinnedVolume

    func start(in container: UIView) {
        guard observation == nil else { return }
        let view = MPVolumeView(frame: .zero)
        view.alpha = AudioConstants.volumeViewAlpha
        view.isUserInteractionEnabled = false
        container.addSubview(view)
        volumeView = view
        lastVolume = AVAudioSession.sharedInstance().outputVolume
        DispatchQueue.main.asyncAfter(deadline: .now() + AudioConstants.volumeResetDelay) { [weak self] in
            self?.pinVolume()
        }
        observation = AVAudioSession.sharedInstance().observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let volume = change.newValue else { return }
            DispatchQueue.main.async { self?.volumeChanged(to: volume) }
        }
    }

    func stop() {
        observation?.invalidate()
        observation = nil
        volumeView?.removeFromSuperview()
        volumeView = nil
    }

    private func volumeChanged(to volume: Float) {
        guard observation != nil else { return }
        defer { lastVolume = volume }
        guard abs(volume - lastVolume) > AudioConstants.volumeChangeTolerance else { return }
        if abs(volume - AudioConstants.pinnedVolume) <= AudioConstants.volumeChangeTolerance, lastVolume != AudioConstants.pinnedVolume {
            return
        }
        onStep?(volume > lastVolume ? AudioConstants.volumeUpUsage : AudioConstants.volumeDownUsage)
        DispatchQueue.main.asyncAfter(deadline: .now() + AudioConstants.volumeResetDelay) { [weak self] in
            self?.pinVolume()
        }
    }

    private func pinVolume() {
        guard let slider = volumeView?.subviews.compactMap({ $0 as? UISlider }).first else { return }
        slider.value = AudioConstants.pinnedVolume
    }
}
