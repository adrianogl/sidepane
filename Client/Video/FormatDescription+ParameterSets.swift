import CoreMedia

extension CMFormatDescription {
    static func makeVideo(codec: VideoCodec, parameterSets: [Data]) -> CMVideoFormatDescription? {
        let joined = parameterSets.reduce(into: Data()) { $0.append($1) }
        return joined.withUnsafeBytes { raw -> CMVideoFormatDescription? in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return nil }
            var pointers: [UnsafePointer<UInt8>] = []
            var sizes: [Int] = []
            var offset = 0
            for set in parameterSets {
                pointers.append(base + offset)
                sizes.append(set.count)
                offset += set.count
            }
            var description: CMFormatDescription?
            let status: OSStatus
            switch codec {
            case .hevc:
                status = CMVideoFormatDescriptionCreateFromHEVCParameterSets(
                    allocator: kCFAllocatorDefault,
                    parameterSetCount: parameterSets.count,
                    parameterSetPointers: pointers,
                    parameterSetSizes: sizes,
                    nalUnitHeaderLength: Int32(VideoConstants.avccLengthSize),
                    extensions: nil,
                    formatDescriptionOut: &description
                )
            case .h264:
                status = CMVideoFormatDescriptionCreateFromH264ParameterSets(
                    allocator: kCFAllocatorDefault,
                    parameterSetCount: parameterSets.count,
                    parameterSetPointers: pointers,
                    parameterSetSizes: sizes,
                    nalUnitHeaderLength: Int32(VideoConstants.avccLengthSize),
                    formatDescriptionOut: &description
                )
            }
            guard status == noErr else {
                NSLog("SidePane: format description failed (%d)", status)
                return nil
            }
            return description
        }
    }
}
