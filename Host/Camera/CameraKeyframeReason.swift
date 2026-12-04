enum CameraKeyframeReason {
    case loss
    case stillWaiting
    case periodic

    var minimumInterval: UInt64 {
        switch self {
        case .loss: CameraConstants.lossKeyframeRequestInterval
        case .stillWaiting: CameraConstants.waitingKeyframeRequestInterval
        case .periodic: CameraConstants.periodicKeyframeRequestInterval
        }
    }
}
