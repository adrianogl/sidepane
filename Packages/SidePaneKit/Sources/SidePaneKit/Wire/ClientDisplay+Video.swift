extension ClientDisplay {
    public var streamSize: VideoSize {
        VideoSize(width: streamWidth, height: streamHeight)
    }

    public func videoSize(requested: VideoSize) -> VideoSize {
        accepts(requested) ? requested : streamSize
    }

    public func preferredVideoSize(panel: VideoSize?) -> VideoSize {
        guard let panel, !panel.isUnspecified else { return .unspecified }
        let isPortrait = orientation == .portrait
        let longSide = max(panel.width, panel.height)
        let shortSide = min(panel.width, panel.height)
        let oriented = isPortrait ? VideoSize(width: shortSide, height: longSide) : VideoSize(width: longSide, height: shortSide)
        guard oriented.width < streamWidth || oriented.height < streamHeight else { return .unspecified }
        if accepts(oriented) {
            return oriented
        }
        let isShorterThanPanel = Double(streamHeight) / Double(streamWidth) < Double(oriented.height) / Double(oriented.width)
        guard isShorterThanPanel, oriented.width < streamWidth else { return .unspecified }
        let fitted = VideoSize(
            width: oriented.width,
            height: UInt16(Double(streamHeight) * Double(oriented.width) / Double(streamWidth) / 2) * 2
        )
        return accepts(fitted) ? fitted : .unspecified
    }

    private func accepts(_ video: VideoSize) -> Bool {
        guard !video.isUnspecified,
              ControlConstants.videoDimensionRange.contains(video.width),
              ControlConstants.videoDimensionRange.contains(video.height),
              video.width.isMultiple(of: 2),
              video.height.isMultiple(of: 2),
              video.width <= streamWidth,
              video.height <= streamHeight
        else { return false }
        let streamAspect = Double(streamWidth) / Double(streamHeight)
        let videoAspect = Double(video.width) / Double(video.height)
        return abs(videoAspect - streamAspect) / streamAspect <= ControlConstants.videoAspectTolerance
    }
}
