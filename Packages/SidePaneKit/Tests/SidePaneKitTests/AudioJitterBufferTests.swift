import Testing
@testable import SidePaneKit

private func filled(_ sequences: [UInt32], target: Int = 3, minimum: Int = 2, maximum: Int = 8) -> AudioJitterBuffer<UInt32> {
    var buffer = AudioJitterBuffer<UInt32>(targetDepth: target, minimumDepth: minimum, maximumDepth: maximum)
    for sequence in sequences {
        _ = buffer.insert(sequence, sequence: sequence)
    }
    return buffer
}

private func played(_ output: AudioJitterOutput<UInt32>) -> UInt32? {
    if case let .frame(frame) = output { return frame }
    return nil
}

private func isMissing(_ output: AudioJitterOutput<UInt32>) -> Bool {
    if case .missing = output { return true }
    return false
}

private func isWaiting(_ output: AudioJitterOutput<UInt32>) -> Bool {
    if case .waiting = output { return true }
    return false
}

@Test func waitsUntilTargetDepthBeforePlaying() {
    var buffer = filled([10, 11])
    #expect(isWaiting(buffer.next()))
    _ = buffer.insert(12, sequence: 12)
    #expect(played(buffer.next()) == 10)
    #expect(played(buffer.next()) == 11)
    #expect(played(buffer.next()) == 12)
}

@Test func playsInSequenceOrderWhenPacketsArriveReordered() {
    var buffer = filled([12, 10, 11])
    #expect(played(buffer.next()) == 10)
    #expect(played(buffer.next()) == 11)
    #expect(played(buffer.next()) == 12)
}

@Test func dropsPacketThatArrivesAfterItsTurn() {
    var buffer = filled([10, 12, 13])
    #expect(played(buffer.next()) == 10)
    #expect(isMissing(buffer.next()))
    #expect(buffer.insert(11, sequence: 11) == .late)
    #expect(played(buffer.next()) == 12)
    #expect(buffer.stats.late == 1)
    #expect(buffer.stats.concealed == 1)
}

@Test func ignoresDuplicatePacket() {
    var buffer = filled([10, 11, 12])
    #expect(buffer.insert(11, sequence: 11) == .duplicate)
    #expect(buffer.depth == 3)
}

@Test func lossInsideTheBufferIsConcealedWithoutRaisingTarget() {
    var buffer = filled([10, 12, 13])
    _ = buffer.next()
    #expect(isMissing(buffer.next()))
    #expect(buffer.targetDepth == 3)
    #expect(buffer.stats.underruns == 0)
}

@Test func underrunRaisesTargetOncePerEpisode() {
    var buffer = filled([10, 11, 12])
    _ = buffer.next()
    _ = buffer.next()
    _ = buffer.next()
    #expect(isMissing(buffer.next()))
    #expect(isMissing(buffer.next()))
    #expect(buffer.targetDepth == 4)
    #expect(buffer.stats.underruns == 1)
}

@Test func targetNeverExceedsMaximum() {
    var buffer = filled([0, 1, 2], target: 3, minimum: 2, maximum: 3)
    for _ in 0..<3 { _ = buffer.next() }
    _ = buffer.next()
    #expect(buffer.targetDepth == 3)
}

@Test func returnsToBufferingAfterLongSilence() {
    var buffer = filled([10, 11, 12])
    for _ in 0..<3 { _ = buffer.next() }
    for _ in 0...AudioJitterConstants.maxConcealedFrames { _ = buffer.next() }
    #expect(buffer.isBuffering)
    #expect(isWaiting(buffer.next()))
}

@Test func jumpsToOldestAvailableAfterLongLossBurst() {
    var buffer = filled([10, 11, 12])
    _ = buffer.next()
    _ = buffer.next()
    _ = buffer.next()
    let burstEnd = UInt32(13 + AudioJitterConstants.maxConcealedFrames + 5)
    _ = buffer.insert(burstEnd, sequence: burstEnd)
    for _ in 0...AudioJitterConstants.maxConcealedFrames { #expect(isMissing(buffer.next())) }
    #expect(played(buffer.next()) == burstEnd)
}

@Test func skipsAFrameWhenBufferStaysTooDeep() {
    let deep = (0..<UInt32(3 + AudioJitterConstants.catchUpMarginFrames + 1)).map { $0 }
    var buffer = filled(deep, target: 3, minimum: 2, maximum: 20)
    var next = UInt32(deep.count)
    for _ in 0..<(AudioJitterConstants.catchUpAfterFrames - 1) {
        _ = buffer.next()
        _ = buffer.insert(next, sequence: next)
        next += 1
    }
    #expect(buffer.stats.skipped == 0)
    _ = buffer.next()
    #expect(buffer.stats.skipped == 1)
}

@Test func lowersTargetAfterLongStretchWithoutUnderrun() {
    var buffer = filled([0, 1, 2, 3], target: 4, minimum: 2, maximum: 8)
    var next: UInt32 = 4
    for _ in 0..<AudioJitterConstants.relaxAfterFrames {
        _ = buffer.next()
        _ = buffer.insert(next, sequence: next)
        next += 1
    }
    #expect(buffer.targetDepth == 3)
}

@Test func sequenceWrapsAroundWithoutReordering() {
    var buffer = filled([UInt32.max - 1, UInt32.max, 0])
    #expect(played(buffer.next()) == UInt32.max - 1)
    #expect(played(buffer.next()) == UInt32.max)
    #expect(played(buffer.next()) == 0)
    #expect(AudioJitterBuffer<UInt32>.isBefore(UInt32.max, 0))
    #expect(!AudioJitterBuffer<UInt32>.isBefore(0, UInt32.max))
}

@Test func largeJumpAheadResynchronizes() {
    var buffer = filled([10, 11, 12])
    _ = buffer.next()
    let far = 11 + AudioJitterConstants.resyncDistanceFrames
    #expect(buffer.insert(far, sequence: far) == .resynced)
    #expect(buffer.isBuffering)
    #expect(buffer.depth == 1)
}

@Test func keepsAtMostTwiceTheMaximumDepth() {
    let sequences = (0..<UInt32(20)).map { $0 }
    let buffer = filled(sequences, target: 3, minimum: 2, maximum: 4)
    #expect(buffer.depth == 8)
    #expect(buffer.stats.skipped == 12)
}

@Test func monoPlayoutConcealsOneFrameThenGoesSilent() {
    var state = AudioPlayoutState(samplesPerFrame: 480, buffer: AudioJitterBuffer(targetDepth: 2, minimumDepth: 2, maximumDepth: 8))
    #expect(state.current.count == 480)
    let voice = [Float](repeating: 0.5, count: 480)
    _ = state.buffer.insert(voice, sequence: 0)
    _ = state.buffer.insert(voice, sequence: 1)
    state.advance()
    #expect(state.current == voice)
    #expect(!state.isConcealing)
    state.advance()
    #expect(state.current == voice)
    state.advance()
    #expect(state.isConcealing)
    #expect(state.current == voice)
    state.advance()
    #expect(!state.isConcealing)
    #expect(state.current == [Float](repeating: 0, count: 480))
}

@Test func playoutWaitsWithSilenceOfFrameSize() {
    var state = AudioPlayoutState(samplesPerFrame: 960)
    state.advance()
    #expect(state.current == [Float](repeating: 0, count: 960))
    #expect(!state.isConcealing)
}

@Test func tighterCatchUpDrainsSmallExcessQuickly() {
    var buffer = AudioJitterBuffer<UInt32>(targetDepth: 3, minimumDepth: 2, maximumDepth: 8, catchUpMarginFrames: 1, catchUpAfterFrames: 20, relaxAfterFrames: 300)
    for sequence in UInt32(0)..<5 {
        _ = buffer.insert(sequence, sequence: sequence)
    }
    var next: UInt32 = 5
    for _ in 0..<19 {
        _ = buffer.next()
        _ = buffer.insert(next, sequence: next)
        next += 1
    }
    #expect(buffer.stats.skipped == 0)
    _ = buffer.next()
    #expect(buffer.stats.skipped == 1)
}

@Test func customRelaxIntervalLowersTargetSooner() {
    var buffer = AudioJitterBuffer<UInt32>(targetDepth: 4, minimumDepth: 2, maximumDepth: 8, relaxAfterFrames: 300)
    for sequence in UInt32(0)..<4 {
        _ = buffer.insert(sequence, sequence: sequence)
    }
    var next: UInt32 = 4
    for _ in 0..<300 {
        _ = buffer.next()
        _ = buffer.insert(next, sequence: next)
        next += 1
    }
    #expect(buffer.targetDepth == 3)
}
