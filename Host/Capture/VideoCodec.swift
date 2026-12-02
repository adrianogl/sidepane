import CoreMedia
import VideoToolbox

enum VideoCodec {
    case hevc
    case h264

    var codecType: CMVideoCodecType {
        switch self {
        case .hevc: kCMVideoCodecType_HEVC
        case .h264: kCMVideoCodecType_H264
        }
    }

    var usesLowLatencyRateControl: Bool {
        self == .h264
    }

    var bitRateKey: CFString {
        usesLowLatencyRateControl ? kVTCompressionPropertyKey_AverageBitRate : kVTCompressionPropertyKey_ConstantBitRate
    }

    var profileLevel: CFString {
        switch self {
        case .hevc: kVTProfileLevel_HEVC_Main_AutoLevel
        case .h264: kVTProfileLevel_H264_High_AutoLevel
        }
    }
}
