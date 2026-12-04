import AVFoundation
import os
import SidePaneKit

final class MicCapture: @unchecked Sendable {
    let sink: AVAudioSinkNode
    private let state: OSAllocatedUnfairLock<MicCaptureBuffer>
    private var converter: AVAudioConverter?
    private var converterInput: AVAudioPCMBuffer?

    init() {
        let state = OSAllocatedUnfairLock(initialState: MicCaptureBuffer(capacity: MicConstants.captureBufferCapacity))
        self.state = state
        sink = AVAudioSinkNode { timestamp, frameCount, bufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: bufferList))
            guard let first = buffers.first, let data = first.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let hostTime = UInt64(AVAudioTime.seconds(forHostTime: timestamp.pointee.mHostTime) * MicConstants.nanosecondsPerSecond)
            let stride = max(Int(first.mNumberChannels), 1)
            state.withLockUnchecked { $0.append(data, frames: Int(frameCount), stride: stride, hostTime: hostTime) }
            return noErr
        }
    }

    func configure(inputFormat: AVAudioFormat, inputLatency: TimeInterval) throws {
        state.withLock {
            $0.count = 0
            $0.inputLatency = UInt64(max(inputLatency, 0) * MicConstants.nanosecondsPerSecond)
        }
        guard inputFormat.sampleRate != Double(WireConstants.audioSampleRate) else {
            converter = nil
            converterInput = nil
            return
        }
        guard let source = AVAudioFormat(standardFormatWithSampleRate: inputFormat.sampleRate, channels: 1),
              let target = AVAudioFormat(standardFormatWithSampleRate: Double(WireConstants.audioSampleRate), channels: 1),
              let converter = AVAudioConverter(from: source, to: target),
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(MicConstants.captureBufferCapacity))
        else { throw MicError.formatUnavailable }
        self.converter = converter
        converterInput = input
        EventLog.write("mic converting \(inputFormat.sampleRate) Hz to \(WireConstants.audioSampleRate) Hz")
    }

    func drain() -> AudioFrame? {
        let chunk = state.withLock { buffer -> AudioFrame? in
            guard buffer.count > 0 else { return nil }
            let frame = AudioFrame(samples: Array(buffer.samples[0..<buffer.count]), timestamp: buffer.firstTimestamp)
            buffer.count = 0
            return frame
        }
        guard let chunk else { return nil }
        guard let converter, let converterInput else { return chunk }
        return resample(chunk, with: converter, input: converterInput)
    }

    func takeStats() -> (largestBlock: Int, droppedSamples: Int) {
        state.withLock { buffer in
            defer {
                buffer.largestBlock = 0
                buffer.droppedSamples = 0
            }
            return (buffer.largestBlock, buffer.droppedSamples)
        }
    }

    private func resample(_ chunk: AudioFrame, with converter: AVAudioConverter, input: AVAudioPCMBuffer) -> AudioFrame? {
        guard let channel = input.floatChannelData?[0] else { return nil }
        let count = min(chunk.samples.count, Int(input.frameCapacity))
        chunk.samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: count) }
        input.frameLength = AVAudioFrameCount(count)
        let ratio = converter.outputFormat.sampleRate / converter.inputFormat.sampleRate
        let capacity = AVAudioFrameCount(Double(count) * ratio) + AVAudioFrameCount(MicConstants.resampleHeadroomFrames)
        guard let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: capacity) else { return nil }
        var isConsumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            guard !isConsumed else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            isConsumed = true
            inputStatus.pointee = .haveData
            return input
        }
        guard status != .error, output.frameLength > 0, let samples = output.floatChannelData?[0] else { return nil }
        return AudioFrame(samples: Array(UnsafeBufferPointer(start: samples, count: Int(output.frameLength))), timestamp: chunk.timestamp)
    }
}
