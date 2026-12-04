import AVFoundation
import os
import SidePaneKit

final class MicPlayout: @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: MicPlayout.makeState())

    var stats: (jitter: AudioJitterStats, targetDepth: Int, depth: Int) {
        state.withLock { ($0.buffer.stats, $0.buffer.targetDepth, $0.buffer.depth) }
    }

    func push(_ samples: [Float], sequence: UInt32) {
        state.withLock { _ = $0.buffer.insert(samples, sequence: sequence) }
    }

    func reset() {
        state.withLock { $0 = Self.makeState() }
    }

    func render(frameCount: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        guard let left = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return }
        let right = buffers.count > 1 ? buffers[1].mData?.assumingMemoryBound(to: Float.self) : nil
        state.withLockUnchecked { playout in
            var written = 0
            while written < frameCount {
                if playout.position >= playout.current.count {
                    playout.advance()
                }
                let count = min(playout.current.count - playout.position, frameCount - written)
                let isConcealing = playout.isConcealing
                let frameLength = Float(playout.current.count)
                let position = playout.position
                playout.current.withUnsafeBufferPointer { samples in
                    for frame in 0..<count {
                        let index = position + frame
                        let gain = isConcealing ? (frameLength - Float(index)) / frameLength : 1
                        let sample = samples[index] * gain
                        left[written + frame] = sample
                        right?[written + frame] = sample
                    }
                }
                playout.position += count
                written += count
            }
        }
    }

    private static func makeState() -> AudioPlayoutState {
        AudioPlayoutState(
            samplesPerFrame: WireConstants.audioFrameSamples,
            buffer: AudioJitterBuffer(
                targetDepth: MicConstants.targetDepthFrames,
                minimumDepth: MicConstants.minimumDepthFrames,
                maximumDepth: MicConstants.maximumDepthFrames,
                catchUpMarginFrames: MicConstants.catchUpMarginFrames,
                catchUpAfterFrames: MicConstants.catchUpAfterFrames,
                relaxAfterFrames: MicConstants.relaxAfterFrames
            )
        )
    }
}
