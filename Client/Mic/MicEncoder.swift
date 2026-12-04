import AVFoundation
import Foundation
import SidePaneKit

final class MicEncoder {
    private let converter: AVAudioConverter
    private let pending: AVAudioPCMBuffer
    private let output: AVAudioCompressedBuffer

    init() throws {
        var opusDescription = AudioStreamBasicDescription(
            mSampleRate: Double(WireConstants.audioSampleRate),
            mFormatID: kAudioFormatOpus,
            mFormatFlags: 0,
            mBytesPerPacket: 0,
            mFramesPerPacket: UInt32(WireConstants.audioFrameSamples),
            mBytesPerFrame: 0,
            mChannelsPerFrame: UInt32(WireConstants.micChannelCount),
            mBitsPerChannel: 0,
            mReserved: 0
        )
        guard let pcmFormat = AVAudioFormat(standardFormatWithSampleRate: Double(WireConstants.audioSampleRate), channels: AVAudioChannelCount(WireConstants.micChannelCount)),
              let opusFormat = AVAudioFormat(streamDescription: &opusDescription),
              let converter = AVAudioConverter(from: pcmFormat, to: opusFormat),
              let pending = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: AVAudioFrameCount(WireConstants.audioFrameSamples))
        else { throw MicError.encoderUnavailable }
        converter.bitRate = MicConstants.bitRate
        self.converter = converter
        self.pending = pending
        output = AVAudioCompressedBuffer(format: opusFormat, packetCapacity: 1, maximumPacketSize: max(converter.maximumOutputPacketSize, 1))
    }

    func encode(_ samples: [Float]) -> Data? {
        guard samples.count == WireConstants.audioFrameSamples, let destination = pending.floatChannelData?[0] else { return nil }
        samples.withUnsafeBufferPointer { destination.update(from: $0.baseAddress!, count: samples.count) }
        pending.frameLength = AVAudioFrameCount(samples.count)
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
                EventLog.write("mic encode failed: \(error)")
            }
            return nil
        }
        return Data(bytes: output.data, count: Int(output.byteLength))
    }
}
