import os
import SidePaneKit

final class SharedClock: @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: ClockSync())

    func record(t0: UInt64, t1: UInt64, t2: UInt64) {
        state.withLock { _ = $0.record(t0: t0, t1: t1, t2: t2) }
    }

    func hostToClient(_ hostTime: UInt64) -> UInt64? {
        state.withLock { $0.hostToClient(hostTime) }
    }

    func clientToHost(_ clientTime: UInt64) -> UInt64? {
        state.withLock { $0.clientToHost(clientTime) }
    }

    func reset() {
        state.withLock { $0 = ClockSync() }
    }
}
