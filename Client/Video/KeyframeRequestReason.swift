enum KeyframeRequestReason {
    case loss
    case stillWaiting

    var minimumInterval: UInt64 {
        switch self {
        case .loss: VideoConstants.lossKeyframeRequestInterval
        case .stillWaiting: VideoConstants.waitingKeyframeRequestInterval
        }
    }
}
