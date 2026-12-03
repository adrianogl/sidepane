import Foundation

public struct ProbeTally: Sendable {
    private var phaseIndex: UInt8?
    private var received = 0
    private var maxSequence: UInt32 = 0
    private var lastSequence: UInt32 = 0
    private var reordered = 0

    public init() {}

    public mutating func record(_ datagram: Data) -> (isProbe: Bool, finished: ProbeReport?) {
        guard let (index, sequence) = ProbeDatagram.parse(datagram) else { return (false, nil) }
        var finished: ProbeReport?
        if index != phaseIndex {
            finished = report()
            phaseIndex = index == ProbeConstants.endPhaseIndex ? nil : index
            received = 0
            maxSequence = 0
            lastSequence = 0
            reordered = 0
        }
        guard phaseIndex != nil else { return (true, finished) }
        received += 1
        if received > 1, sequence < lastSequence { reordered += 1 }
        lastSequence = sequence
        maxSequence = max(maxSequence, sequence)
        return (true, finished)
    }

    private func report() -> ProbeReport? {
        guard let phaseIndex, received > 0 else { return nil }
        return ProbeReport(phaseIndex: phaseIndex, received: received, expected: Int(maxSequence) + 1, reordered: reordered)
    }
}
