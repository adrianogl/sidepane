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

    private init(bitRate: Int, frameRate: Int32) {
        self.bitRate = bitRate
        self.frameRate = frameRate
    }

    var weakLink: BitrateProfile {
        BitrateProfile(bitRate: min(bitRate, EncoderConstants.tailscaleBitRate), frameRate: frameRate)
    }

    func target(at quality: QualityLadder, mode: VideoQualityMode) -> StreamTarget {
        mode.target(baseBitRate: bitRate, baseFrameRate: frameRate, quality: quality)
    }
}
