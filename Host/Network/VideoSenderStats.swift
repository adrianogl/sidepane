import SidePaneKit

struct VideoSenderStats {
    var framesSent = 0
    var bytesSent = 0
    var keyframesSent = 0
    var keyframeRequests = 0
    var datagramsSent = 0
    var framesDropped = 0
    var datagramsRetransmitted = 0
    var nacks = 0
    var datagramsRetransmittedAgain = 0
    var encodeDurations = LatencyStats(capacity: NetworkConstants.encodeStatsCapacity)
}
