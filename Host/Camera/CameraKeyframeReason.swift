enum CameraKeyframeReason {
    case loss
    case stillWaiting

    var minimumInterval: UInt64 {
        switch self {
        case .loss: CameraConstants.lossKeyframeRequestInterval
        case .stillWaiting: CameraConstants.waitingKeyframeRequestInterval
        }
    }
}
