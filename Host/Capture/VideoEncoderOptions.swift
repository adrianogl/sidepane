struct VideoEncoderOptions: Sendable {
    var codecs: [VideoCodec] = [.hevc, .h264]
    var lowLatencyCodecs: Set<VideoCodec> = [.h264]
    var maxFramesInFlight = EncoderConstants.maxFramesInFlight
    var averageBitRateCodecs: Set<VideoCodec> = [.hevc]
    var limitsDataRate = true

    static let standard = VideoEncoderOptions()
}
