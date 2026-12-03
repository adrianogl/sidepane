struct CongestionMonitor {
    private(set) var isCongested = false
    private var calmWindows = 0
    private var congestedWindows = 0
    private var startupWindowsLeft = NetworkConstants.congestionStartupWindows

    @discardableResult
    mutating func record(datagramsSent: Int, retransmitted: Int) -> Bool {
        guard startupWindowsLeft == 0 else {
            startupWindowsLeft -= 1
            return isCongested
        }
        guard datagramsSent >= NetworkConstants.congestionMinDatagrams else {
            congestedWindows = 0
            recordCalmWindow()
            return isCongested
        }
        let ratio = Double(retransmitted) / Double(datagramsSent)
        if ratio > NetworkConstants.congestionRetransmitRatio {
            calmWindows = 0
            congestedWindows += 1
            if congestedWindows >= NetworkConstants.congestionTriggerWindows {
                isCongested = true
            }
            return isCongested
        }
        congestedWindows = 0
        if ratio <= NetworkConstants.congestionRecoverRatio {
            recordCalmWindow()
        } else {
            calmWindows = 0
        }
        return isCongested
    }

    private mutating func recordCalmWindow() {
        guard isCongested else { return }
        calmWindows += 1
        guard calmWindows >= NetworkConstants.congestionRecoverWindows else { return }
        isCongested = false
        calmWindows = 0
    }
}
