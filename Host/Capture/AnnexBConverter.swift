import CoreMedia
import Foundation

enum AnnexBConverter {
    static func convert(_ sampleBuffer: CMSampleBuffer, codec: VideoCodec, isKeyframe: Bool) -> Data? {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return nil }
        let parameterSets = isKeyframe ? Self.parameterSets(of: sampleBuffer, codec: codec) : []
        let blockLength = CMBlockBufferGetDataLength(blockBuffer)
        let parameterLength = parameterSets.reduce(0) { $0 + $1.count + EncoderConstants.annexBStartCode.count }

        var output = Data(capacity: parameterLength + blockLength)
        for set in parameterSets {
            output.append(contentsOf: EncoderConstants.annexBStartCode)
            output.append(set)
        }

        var totalLength = 0
        var pointer: UnsafeMutablePointer<CChar>?
        guard CMBlockBufferGetDataPointer(blockBuffer, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &totalLength, dataPointerOut: &pointer) == kCMBlockBufferNoErr,
              let pointer else { return nil }

        let raw = UnsafeRawPointer(pointer)
        var offset = 0
        while offset + EncoderConstants.avccLengthSize <= totalLength {
            let naluLength = Int(UInt32(bigEndian: raw.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
            offset += EncoderConstants.avccLengthSize
            guard naluLength > 0, offset + naluLength <= totalLength else { return nil }
            output.append(contentsOf: EncoderConstants.annexBStartCode)
            output.append(raw.advanced(by: offset).assumingMemoryBound(to: UInt8.self), count: naluLength)
            offset += naluLength
        }
        return output
    }

    private static func parameterSets(of sampleBuffer: CMSampleBuffer, codec: VideoCodec) -> [Data] {
        guard let format = CMSampleBufferGetFormatDescription(sampleBuffer) else { return [] }
        var count = 0
        switch codec {
        case .hevc:
            CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, parameterSetIndex: 0, parameterSetPointerOut: nil, parameterSetSizeOut: nil, parameterSetCountOut: &count, nalUnitHeaderLengthOut: nil)
        case .h264:
            CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: 0, parameterSetPointerOut: nil, parameterSetSizeOut: nil, parameterSetCountOut: &count, nalUnitHeaderLengthOut: nil)
        }
        return (0..<count).compactMap { index in
            var pointer: UnsafePointer<UInt8>?
            var size = 0
            let status: OSStatus
            switch codec {
            case .hevc:
                status = CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, parameterSetIndex: index, parameterSetPointerOut: &pointer, parameterSetSizeOut: &size, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil)
            case .h264:
                status = CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: index, parameterSetPointerOut: &pointer, parameterSetSizeOut: &size, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil)
            }
            guard status == noErr, let pointer else { return nil }
            return Data(bytes: pointer, count: size)
        }
    }
}
