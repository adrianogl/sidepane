import Testing
import Foundation
@testable import SidePaneKit

@Test func probeDatagramRoundTrips() {
    let datagram = ProbeDatagram.make(phaseIndex: 3, sequence: 70_000)
    #expect(datagram.count == WireConstants.maxDatagramSize)
    #expect(ProbeDatagram.parse(datagram)! == (3, 70_000))
}

@Test func tallyReportsLossAndReorderWhenPhaseChanges() {
    var tally = ProbeTally()
    for sequence: UInt32 in [0, 1, 3, 2, 5] {
        #expect(tally.record(ProbeDatagram.make(phaseIndex: 0, sequence: sequence)).finished == nil)
    }
    let result = tally.record(ProbeDatagram.make(phaseIndex: ProbeConstants.endPhaseIndex, sequence: 0))
    #expect(result.isProbe)
    #expect(result.finished == ProbeReport(phaseIndex: 0, received: 5, expected: 6, reordered: 1))
    #expect(tally.record(ProbeDatagram.make(phaseIndex: ProbeConstants.endPhaseIndex, sequence: 1)).finished == nil)
}

@Test func tallyIgnoresVideoDatagrams() {
    var tally = ProbeTally()
    #expect(!tally.record(Data(repeating: 7, count: 100)).isProbe)
}
