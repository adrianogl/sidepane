struct ReplayWindow: Sendable {
    private var highest: UInt64?
    private var seen: UInt64 = 0

    var nextExpected: UInt64 {
        guard let highest else { return 0 }
        return highest &+ 1
    }

    func accepts(_ counter: UInt64) -> Bool {
        guard let highest else { return true }
        if counter > highest { return true }
        let distance = highest - counter
        guard distance < SecurityConstants.replayWindowSize else { return false }
        return seen & (1 << distance) == 0
    }

    mutating func mark(_ counter: UInt64) {
        guard let current = highest else {
            highest = counter
            seen = 1
            return
        }
        if counter > current {
            let shift = counter - current
            seen = shift < SecurityConstants.replayWindowSize ? (seen << shift) | 1 : 1
            highest = counter
            return
        }
        seen |= 1 << (current - counter)
    }
}
