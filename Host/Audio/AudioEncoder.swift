import AVFoundation
import Foundation
import SidePaneKit

final class AudioEncoder {
    private let converter: AVAudioConverter
    private let pending: AVAudioPCMBuffer
    private let output: AVAudioCompressedBuffer
    private let onFrame: (EncodedAudioFrame) -> Void
    private var pendingTimestamp: UInt64 = 0
    private var hasReportedFormat = false

    init(onFrame: @escaping (EncodedAudioFrame) -> Void) throws {
        var opusDescription = AudioStreamBasicDescription(
            mSampleRate: Double(WireConstants.audioSampleRate),
            mFormatID: kAudioFormatOpus,
            mFormatFlags: 0,
            mBytesPerPacket: 0,
            mFramesPerPacket: UInt32(WireConstants.audioFrameSamples),
            mBytesPerFrame: 0,
            mChannelsPerFrame: UInt32(WireConstants.audioChannelCount),
            mBitsPerChannel: 0,
            mReserved: 0
        )
        guard let pcmFormat = AVAudioFormat(standardFormatWithSampleRate: Double(WireConstants.audioSampleRate), channels: AVAudioChannelCount(WireConstants.audioChannelCount)),
              let opusFormat = AVAudioFormat(streamDescription: &opusDescription),
              let converter = AVAudioConverter(from: pcmFormat, to: opusFormat),
              let pending = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: AVAudioFrameCount(WireConstants.audioFrameSamples))
        else { throw AudioCaptureError.encoderUnavailable }
        converter.bitRate = AudioConstants.bitRate
        self.converter = converter
        self.pending = pending
        output = AVAudioCompressedBuffer(format: opusFormat, packetCapacity: 1, maximumPacketSize: max(converter.maximumOutputPacketSize, 1))
        self.onFrame = onFrame
    }

    func encode(_ sampleBuffer: CMSampleBuffer) {
        guard let description = sampleBuffer.formatDescription?.audioStreamBasicDescription, Self.isSupported(description) else {
            reportUnsupportedFormat(sampleBuffer)
            return
        }
        let frameCount = sampleBuffer.numSamples
        let startTimestamp = UInt64(max(0, sampleBuffer.presentationTimeStamp.seconds) * Double(AudioConstants.nanosecondsPerSecond))
        try? sampleBuffer.withAudioBufferList { list, _ in
            let sources = list.compactMap { $0.mData?.assumingMemoryBound(to: Float.self) }
            guard !sources.isEmpty, let destinations = pending.floatChannelData else { return }
            var offset = 0
            while offset < frameCount {
                let filled = Int(pending.frameLength)
                if filled == 0 {
                    pendingTimestamp = startTimestamp + UInt64(offset) * AudioConstants.nanosecondsPerSecond / UInt64(WireConstants.audioSampleRate)
                }
                let count = min(frameCount - offset, Int(pending.frameCapacity) - filled)
                for channel in 0..<WireConstants.audioChannelCount {
                    let source = sources[min(channel, sources.count - 1)]
                    (destinations[channel] + filled).update(from: source + offset, count: count)
                }
                pending.frameLength += AVAudioFrameCount(count)
                offset += count
                if pending.frameLength == pending.frameCapacity {
                    flush()
                }
            }
        }
    }

    func reset() {
        pending.frameLength = 0
        converter.reset()
    }

    private func flush() {
        var isConsumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { [pending] _, inputStatus in
            guard !isConsumed else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            isConsumed = true
            inputStatus.pointee = .haveData
            return pending
        }
        pending.frameLength = 0
        guard status != .error, output.packetCount > 0, output.byteLength > 0 else {
            if let error {
                NSLog("SidePane: audio encode failed: %@", String(describing: error))
            }
            return
        }
        onFrame(EncodedAudioFrame(captureTimestamp: pendingTimestamp, data: Data(bytes: output.data, count: Int(output.byteLength))))
    }

    private func reportUnsupportedFormat(_ sampleBuffer: CMSampleBuffer) {
        guard !hasReportedFormat else { return }
        hasReportedFormat = true
        NSLog("SidePane: unsupported system audio format %@", String(describing: sampleBuffer.formatDescription))
    }

    private static func isSupported(_ description: AudioStreamBasicDescription) -> Bool {
        description.mFormatID == kAudioFormatLinearPCM
            && description.mSampleRate == Double(WireConstants.audioSampleRate)
            && description.mFormatFlags & kAudioFormatFlagIsFloat != 0
            && description.mFormatFlags & kAudioFormatFlagIsNonInterleaved != 0
            && description.mBitsPerChannel == 32
            && (1...WireConstants.audioChannelCount).contains(Int(description.mChannelsPerFrame))
    }
}
