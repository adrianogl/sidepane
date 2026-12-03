import AVFoundation
import Foundation
import SidePaneKit

final class AudioDecoder {
    private let converter: AVAudioConverter
    private let input: AVAudioCompressedBuffer
    private let output: AVAudioPCMBuffer

    init() throws {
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
        guard let opusFormat = AVAudioFormat(streamDescription: &opusDescription),
              let pcmFormat = AVAudioFormat(
                  commonFormat: .pcmFormatFloat32,
                  sampleRate: Double(WireConstants.audioSampleRate),
                  channels: AVAudioChannelCount(WireConstants.audioChannelCount),
                  interleaved: true
              ),
              let converter = AVAudioConverter(from: opusFormat, to: pcmFormat),
              let output = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: AVAudioFrameCount(AudioConstants.decodedFrameCapacity))
        else { throw AudioError.decoderUnavailable }
        self.converter = converter
        self.output = output
        input = AVAudioCompressedBuffer(format: opusFormat, packetCapacity: 1, maximumPacketSize: WireConstants.maxAudioPayload)
    }

    func decode(_ payload: Data) -> [Float]? {
        guard !payload.isEmpty, payload.count <= WireConstants.maxAudioPayload, let descriptions = input.packetDescriptions else { return nil }
        payload.withUnsafeBytes { input.data.copyMemory(from: $0.baseAddress!, byteCount: payload.count) }
        input.byteLength = UInt32(payload.count)
        input.packetCount = 1
        descriptions[0] = AudioStreamPacketDescription(mStartOffset: 0, mVariableFramesInPacket: 0, mDataByteSize: UInt32(payload.count))
        output.frameLength = 0
        var isConsumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { [input] _, inputStatus in
            guard !isConsumed else {
                inputStatus.pointee = .noDataNow
                return nil
            }
            isConsumed = true
            inputStatus.pointee = .haveData
            return input
        }
        guard status != .error, output.frameLength > 0, let samples = output.floatChannelData?[0] else { return nil }
        return Array(UnsafeBufferPointer(start: samples, count: Int(output.frameLength) * WireConstants.audioChannelCount))
    }
}
