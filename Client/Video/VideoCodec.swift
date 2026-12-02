enum VideoCodec {
    case hevc
    case h264

    static func detect(in bytes: UnsafeRawBufferPointer, units: [Range<Int>]) -> VideoCodec {
        let hasVPS = units.contains { hevcType(bytes[$0.lowerBound]) == VideoConstants.hevcVPSType }
        return hasVPS ? .hevc : .h264
    }

    func isParameterSet(_ header: UInt8) -> Bool {
        switch self {
        case .hevc: VideoConstants.hevcParameterSetTypes.contains(Self.hevcType(header))
        case .h264: VideoConstants.h264ParameterSetTypes.contains(header & VideoConstants.h264TypeMask)
        }
    }

    private static func hevcType(_ header: UInt8) -> UInt8 {
        (header >> VideoConstants.hevcTypeShift) & VideoConstants.hevcTypeMask
    }
}
