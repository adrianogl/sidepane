import AVFoundation
import Foundation
import SidePaneKit

final class AudioPlayer {
    private let sourceNode: AVAudioSourceNode

    init(playout: AudioPlayout) throws {
        guard let format = AVAudioFormat(
            standardFormatWithSampleRate: Double(WireConstants.audioSampleRate),
            channels: AVAudioChannelCount(WireConstants.audioChannelCount)
        ) else { throw AudioError.formatUnavailable }
        sourceNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            playout.render(frameCount: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
    }

    func start() throws {
        try ClientAudioEngine.shared.setPlayback(sourceNode)
    }

    func stop() {
        ClientAudioEngine.shared.removePlayback(sourceNode)
    }
}
