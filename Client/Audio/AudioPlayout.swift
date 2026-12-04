import AVFoundation
import os
import SidePaneKit

final class AudioPlayout: @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: AudioPlayoutState(samplesPerFrame: WireConstants.audioFrameSamples * WireConstants.audioChannelCount))

    var stats: (jitter: AudioJitterStats, targetDepth: Int, depth: Int) {
        state.withLock { ($0.buffer.stats, $0.buffer.targetDepth, $0.buffer.depth) }
    }

    func push(_ samples: [Float], sequence: UInt32) {
        state.withLock { _ = $0.buffer.insert(samples, sequence: sequence) }
    }

    func render(frameCount: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        guard buffers.count >= WireConstants.audioChannelCount,
              let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
              let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
        else { return }
        state.withLockUnchecked { playout in
            var written = 0
            while written < frameCount {
                if playout.position >= playout.current.count {
                    playout.advance()
                }
                let available = (playout.current.count - playout.position) / WireConstants.audioChannelCount
                let count = min(available, frameCount - written)
                let isConcealing = playout.isConcealing
                let frameLength = Float(playout.current.count / WireConstants.audioChannelCount)
                let position = playout.position
                playout.current.withUnsafeBufferPointer { samples in
                    for frame in 0..<count {
                        let base = position + frame * WireConstants.audioChannelCount
                        let gain = isConcealing ? (frameLength - Float(base / WireConstants.audioChannelCount)) / frameLength : 1
                        left[written + frame] = samples[base] * gain
                        right[written + frame] = samples[base + 1] * gain
                    }
                }
                playout.position += count * WireConstants.audioChannelCount
                written += count
            }
        }
    }
}
