import SidePaneKit

struct BitrateProfile: Equatable {
    let bitRate: Int
    let frameRate: Int32

    init(kind: LinkKind) {
        switch kind {
        case .lan:
            bitRate = EncoderConstants.lanBitRate
        case .tailscale:
            bitRate = EncoderConstants.tailscaleBitRate
        }
        frameRate = EncoderConstants.frameRate
    }

    func bitRate(isDegraded: Bool) -> Int {
        isDegraded ? bitRate / EncoderConstants.degradedBitRateDivisor : bitRate
    }

    func frameRate(isDegraded: Bool) -> Int32 {
        isDegraded ? min(frameRate, EncoderConstants.degradedFrameRate) : frameRate
    }
}
