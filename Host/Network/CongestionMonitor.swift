struct CongestionMonitor {
    private(set) var isCongested = false
    private var calmWindows = 0

    @discardableResult
    mutating func record(datagramsSent: Int, retransmitted: Int) -> Bool {
        guard datagramsSent >= NetworkConstants.congestionMinDatagrams else { return isCongested }
        let ratio = Double(retransmitted) / Double(datagramsSent)
        if ratio > NetworkConstants.congestionRetransmitRatio {
            isCongested = true
            calmWindows = 0
        } else if isCongested, ratio <= NetworkConstants.congestionRecoverRatio {
            calmWindows += 1
            if calmWindows >= NetworkConstants.congestionRecoverWindows {
                isCongested = false
                calmWindows = 0
            }
        } else {
            calmWindows = 0
        }
        return isCongested
    }
}
