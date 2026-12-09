extension VideoQualityMode {
    public func target(baseBitRate: Int, baseFrameRate: Int32, quality: QualityLadder) -> StreamTarget {
        let degradedFrameRate = min(baseFrameRate, ProfileConstants.degradedFrameRate)
        switch self {
        case .auto:
            return StreamTarget(
                bitRate: Int(Double(baseBitRate) * quality.bitRateFactor),
                frameRate: quality.isLowest ? degradedFrameRate : baseFrameRate
            )
        case .smooth:
            let cappedBitRate = min(baseBitRate, ProfileConstants.smoothMaxBitRate)
            return StreamTarget(bitRate: Int(Double(cappedBitRate) * quality.bitRateFactor), frameRate: baseFrameRate)
        case .sharp:
            let floorBitRate = min(baseBitRate, ProfileConstants.sharpMinBitRate)
            let sharpBitRate = min(max(baseBitRate, floorBitRate), ProfileConstants.sharpMaxBitRate)
            return StreamTarget(
                bitRate: quality.isLowest ? floorBitRate : sharpBitRate,
                frameRate: quality.level == 0 ? baseFrameRate : degradedFrameRate
            )
        }
    }
}
