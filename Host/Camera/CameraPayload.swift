import CoreMedia
import Foundation

enum CameraPayload {
    static func nalUnits(in bytes: UnsafeRawBufferPointer) -> [Range<Int>]? {
        var units: [Range<Int>] = []
        var offset = 0
        while offset < bytes.count {
            guard offset + CameraConstants.nalLengthSize <= bytes.count else { return nil }
            let length = Int(UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
            let start = offset + CameraConstants.nalLengthSize
            guard length > 0, start + length <= bytes.count else { return nil }
            units.append(start..<start + length)
            offset = start + length
        }
        return units.isEmpty ? nil : units
    }

    static func isParameterSet(_ header: UInt8) -> Bool {
        CameraConstants.hevcParameterSetTypes.contains((header >> CameraConstants.hevcTypeShift) & CameraConstants.hevcTypeMask)
    }

    static func makeFormat(parameterSets: [Data]) -> CMVideoFormatDescription? {
        let joined = parameterSets.reduce(into: Data()) { $0.append($1) }
        return joined.withUnsafeBytes { raw -> CMVideoFormatDescription? in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return nil }
            var pointers: [UnsafePointer<UInt8>] = []
            var offset = 0
            for set in parameterSets {
                pointers.append(base + offset)
                offset += set.count
            }
            var description: CMFormatDescription?
            let status = CMVideoFormatDescriptionCreateFromHEVCParameterSets(
                allocator: kCFAllocatorDefault,
                parameterSetCount: parameterSets.count,
                parameterSetPointers: pointers,
                parameterSetSizes: parameterSets.map(\.count),
                nalUnitHeaderLength: Int32(CameraConstants.nalLengthSize),
                extensions: nil,
                formatDescriptionOut: &description
            )
            guard status == noErr else {
                NSLog("SidePane: camera format description failed (%d)", status)
                return nil
            }
            return description
        }
    }

    static func makeSampleBuffer(
        from bytes: UnsafeRawBufferPointer,
        units: [Range<Int>],
        format: CMVideoFormatDescription,
        presentationTime: CMTime
    ) -> CMSampleBuffer? {
        let slices = units.filter { !isParameterSet(bytes[$0.lowerBound]) }
        let total = slices.reduce(0) { $0 + CameraConstants.nalLengthSize + $1.count }
        guard total > 0, let source = bytes.baseAddress else { return nil }

        var blockBuffer: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: total,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: total,
            flags: kCMBlockBufferAssureMemoryNowFlag,
            blockBufferOut: &blockBuffer
        ) == kCMBlockBufferNoErr, let blockBuffer else { return nil }

        var pointer: UnsafeMutablePointer<CChar>?
        guard CMBlockBufferGetDataPointer(
            blockBuffer,
            atOffset: 0,
            lengthAtOffsetOut: nil,
            totalLengthOut: nil,
            dataPointerOut: &pointer
        ) == kCMBlockBufferNoErr, let pointer else { return nil }

        let destination = UnsafeMutableRawPointer(pointer)
        var offset = 0
        for unit in slices {
            let length = CameraConstants.nalLengthSize + unit.count
            (destination + offset).copyMemory(from: source + unit.lowerBound - CameraConstants.nalLengthSize, byteCount: length)
            offset += length
        }

        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: presentationTime, decodeTimeStamp: .invalid)
        var sampleSize = total
        var sampleBuffer: CMSampleBuffer?
        guard CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault,
            dataBuffer: blockBuffer,
            formatDescription: format,
            sampleCount: 1,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleSizeEntryCount: 1,
            sampleSizeArray: &sampleSize,
            sampleBufferOut: &sampleBuffer
        ) == noErr else { return nil }
        return sampleBuffer
    }
}
