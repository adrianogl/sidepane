import CoreMedia

enum AnnexB {
    static func nalUnits(in bytes: UnsafeRawBufferPointer) -> [Range<Int>] {
        var units: [Range<Int>] = []
        units.reserveCapacity(VideoConstants.expectedNALUnitsPerFrame)
        let count = bytes.count
        var index = 0
        var currentStart: Int?
        while index + 2 < count {
            if bytes[index + 2] > 1 {
                index += 3
                continue
            }
            guard bytes[index] == 0, bytes[index + 1] == 0, bytes[index + 2] == 1 else {
                index += 1
                continue
            }
            if let start = currentStart {
                appendUnit(start..<trimmedEnd(bytes, start: start, end: index), to: &units)
            }
            index += VideoConstants.startCodeLength
            currentStart = index
        }
        if let start = currentStart {
            appendUnit(start..<count, to: &units)
        }
        return units
    }

    static func makeSampleBuffer(
        from bytes: UnsafeRawBufferPointer,
        units: [Range<Int>],
        codec: VideoCodec,
        format: CMVideoFormatDescription,
        presentationTime: CMTime
    ) -> CMSampleBuffer? {
        var total = 0
        for unit in units where !codec.isParameterSet(bytes[unit.lowerBound]) {
            total += VideoConstants.avccLengthSize + unit.count
        }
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
        for unit in units where !codec.isParameterSet(bytes[unit.lowerBound]) {
            destination.storeBytes(of: UInt32(unit.count).bigEndian, toByteOffset: offset, as: UInt32.self)
            offset += VideoConstants.avccLengthSize
            (destination + offset).copyMemory(from: source + unit.lowerBound, byteCount: unit.count)
            offset += unit.count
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

    private static func trimmedEnd(_ bytes: UnsafeRawBufferPointer, start: Int, end: Int) -> Int {
        var end = end
        while end > start, bytes[end - 1] == 0 {
            end -= 1
        }
        return end
    }

    private static func appendUnit(_ unit: Range<Int>, to units: inout [Range<Int>]) {
        guard !unit.isEmpty else { return }
        units.append(unit)
    }
}
