import CoreMedia

enum VideoCodec {
    case hevc
    case h264

    var codecType: CMVideoCodecType {
        switch self {
        case .hevc: kCMVideoCodecType_HEVC
        case .h264: kCMVideoCodecType_H264
        }
    }
}
