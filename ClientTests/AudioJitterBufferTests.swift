import Testing
@testable import SidePane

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
    for _ in 0...AudioConstants.maxConcealedFrames { _ = buffer.next() }
    #expect(buffer.isBuffering)
    #expect(isWaiting(buffer.next()))
}

@Test func jumpsToOldestAvailableAfterLongLossBurst() {
    var buffer = filled([10, 11, 12])
    _ = buffer.next()
    _ = buffer.next()
    _ = buffer.next()
    let burstEnd = UInt32(13 + AudioConstants.maxConcealedFrames + 5)
    _ = buffer.insert(burstEnd, sequence: burstEnd)
    for _ in 0...AudioConstants.maxConcealedFrames { #expect(isMissing(buffer.next())) }
    #expect(played(buffer.next()) == burstEnd)
}

@Test func skipsAFrameWhenBufferStaysTooDeep() {
    let deep = (0..<UInt32(3 + AudioConstants.catchUpMarginFrames + 1)).map { $0 }
    var buffer = filled(deep, target: 3, minimum: 2, maximum: 20)
    var next = UInt32(deep.count)
    for _ in 0..<(AudioConstants.catchUpAfterFrames - 1) {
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
    for _ in 0..<AudioConstants.relaxAfterFrames {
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
    let far = 11 + AudioConstants.resyncDistanceFrames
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

@Test func opusDecoderIsAvailable() throws {
    _ = try AudioDecoder()
}
