import CryptoKit
import Foundation
import Testing
@testable import SidePaneKit

private func makeFrame(id: UInt32, size: Int, isKeyframe: Bool = false) -> EncodedFrame {
    EncodedFrame(
        frameID: id,
        captureTimestamp: UInt64(id) * 16_666_667,
        isKeyframe: isKeyframe,
        data: Data((0..<size).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ Int(id)) })
    )
}

private func deliveredFrames(_ events: [ReassemblyEvent]) -> [EncodedFrame] {
    events.compactMap { event in
        guard case .frame(let frame) = event else { return nil }
        return frame
    }
}

@Test func packetizerReturnsNothingForEmptyFrame() {
    #expect(Packetizer.packets(for: makeFrame(id: 1, size: 0)).isEmpty)
}

@Test func packetizerHandlesOneByteFrame() {
    let packets = Packetizer.packets(for: makeFrame(id: 7, size: 1, isKeyframe: true))
    #expect(packets.count == 1)
    #expect(packets[0].payload.count == 1)
    #expect(packets[0].header.fragmentIndex == 0)
    #expect(packets[0].header.fragmentCount == 1)
    #expect(packets[0].header.isKeyframe)
    #expect(packets[0].header.frameID == 7)
}

@Test func packetizerSplitsExactMultipleWithoutEmptyTail() {
    let payload = WireConstants.maxVideoPayload
    let packets = Packetizer.packets(for: makeFrame(id: 1, size: payload * 3))
    #expect(packets.count == 3)
    #expect(packets.allSatisfy { $0.payload.count == payload })
}

@Test func packetizerNumbersFragmentsAndRespectsDatagramBudget() {
    let frame = makeFrame(id: 99, size: 10_000)
    let packets = Packetizer.packets(for: frame)
    #expect(packets.count == 9)
    #expect(packets.map(\.header.fragmentIndex) == Array(0..<9))
    #expect(packets.allSatisfy { $0.header.fragmentCount == 9 })
    #expect(packets.allSatisfy { $0.header.frameID == 99 && $0.header.captureTimestamp == frame.captureTimestamp })
    #expect(packets.allSatisfy { $0.serialized().count <= WireConstants.maxDatagramSize - WireConstants.sealedOverhead })
    #expect(packets.last?.payload.count == 10_000 - 8 * WireConstants.maxVideoPayload)
    #expect(packets.reduce(Data()) { $0 + $1.payload } == frame.data)
}

@Test func packetizerHonorsCustomPayloadSize() {
    let packets = Packetizer.packets(for: makeFrame(id: 1, size: 25), maxPayload: 10)
    #expect(packets.map(\.payload.count) == [10, 10, 5])
}

@Test func reassemblesInOrder() {
    let frame = makeFrame(id: 1, size: 5_000, isKeyframe: true)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    let events = Packetizer.packets(for: frame).flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame)])
}

@Test func reassemblesInReverseOrder() {
    let frame = makeFrame(id: 1, size: 5_000)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    let events = Packetizer.packets(for: frame).reversed().flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame)])
}

@Test func reassemblesShuffledAndDeliversOnLastFragment() {
    let frame = makeFrame(id: 3, size: 20_000)
    var generator = SeededGenerator(seed: 0xC0FFEE)
    let packets = Packetizer.packets(for: frame).shuffled(using: &generator)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    for packet in packets.dropLast() {
        #expect(reassembler.ingest(packet, now: now).isEmpty)
    }
    #expect(reassembler.ingest(packets[packets.count - 1], now: now) == [.frame(frame)])
}

@Test func ignoresDuplicates() {
    let frame = makeFrame(id: 1, size: 3_000)
    let packets = Packetizer.packets(for: frame)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    #expect(reassembler.ingest(packets[0], now: now).isEmpty)
    #expect(reassembler.ingest(packets[0], now: now).isEmpty)
    #expect(reassembler.ingest(packets[1], now: now).isEmpty)
    #expect(reassembler.ingest(packets[2], now: now) == [.frame(frame)])
    #expect(reassembler.ingest(packets[2], now: now).isEmpty)
}

private func losses(_ events: [ReassemblyEvent]) -> [UInt32] {
    events.compactMap { event in
        guard case .lost(let frameID) = event else { return nil }
        return frameID
    }
}

private func nacks(_ events: [ReassemblyEvent]) -> [ReassemblyEvent] {
    events.filter { event in
        guard case .nack = event else { return false }
        return true
    }
}

@Test func holdsNewerFrameUntilOlderCompletes() {
    let frame1 = makeFrame(id: 1, size: 3_000)
    let frame2 = makeFrame(id: 2, size: 1_000)
    let packets1 = Packetizer.packets(for: frame1)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    #expect(reassembler.ingest(packets1[0], now: now).isEmpty)
    #expect(Packetizer.packets(for: frame2).flatMap { reassembler.ingest($0, now: now) }.isEmpty)
    let events = packets1.dropFirst().flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame1), .frame(frame2)])
}

@Test func lostHeadReleasesNewerFrames() {
    let frame2 = makeFrame(id: 2, size: 1_000)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    _ = reassembler.ingest(Packetizer.packets(for: makeFrame(id: 1, size: 3_000))[0], now: now)
    _ = Packetizer.packets(for: frame2).flatMap { reassembler.ingest($0, now: now) }
    let events = reassembler.expire(now: now + .milliseconds(101)).filter { if case .nack = $0 { return false } else { return true } }
    #expect(events == [.lost(frameID: 1), .frame(frame2)])
    #expect(reassembler.expire(now: now + .seconds(1)).isEmpty)
}

@Test func expiresIncompleteFrameAfterDeadline() {
    let frame = makeFrame(id: 5, size: 3_000)
    let packets = Packetizer.packets(for: frame)
    var reassembler = Reassembler()
    let start = ContinuousClock.now
    #expect(reassembler.ingest(packets[0], now: start).isEmpty)
    #expect(reassembler.ingest(packets[1], now: start + .milliseconds(90)).isEmpty)
    #expect(losses(reassembler.expire(now: start + .milliseconds(100))).isEmpty)
    #expect(losses(reassembler.expire(now: start + .milliseconds(101))) == [5])
    #expect(reassembler.ingest(packets[2], now: start + .milliseconds(102)) != [.frame(frame)])
}

@Test func expiryDropsFramesInOrderIncludingNeverSeenOnes() {
    var reassembler = Reassembler()
    let start = ContinuousClock.now
    _ = reassembler.ingest(Packetizer.packets(for: makeFrame(id: 4, size: 3_000))[0], now: start)
    _ = reassembler.ingest(Packetizer.packets(for: makeFrame(id: 2, size: 3_000))[0], now: start)
    _ = reassembler.ingest(Packetizer.packets(for: makeFrame(id: 6, size: 3_000))[0], now: start + .milliseconds(80))
    #expect(losses(reassembler.expire(now: start + .milliseconds(150))) == [2, 3, 4])
    #expect(losses(reassembler.expire(now: start + .milliseconds(200))) == [5, 6])
}

@Test func nacksGapsAtOnceAndTailAfterDelay() {
    let packets = Packetizer.packets(for: makeFrame(id: 10, size: 4_000))
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    _ = reassembler.ingest(packets[0], now: now)
    _ = reassembler.ingest(packets[2], now: now)
    #expect(reassembler.expire(now: now) == [.nack(frameID: 10, fragments: [1])])
    #expect(reassembler.expire(now: now + .milliseconds(10)).isEmpty)
    #expect(reassembler.expire(now: now + .milliseconds(25)) == [.nack(frameID: 10, fragments: [1, 3])])
}

@Test func nacksWholeFrameNeverSeen() {
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    _ = Packetizer.packets(for: makeFrame(id: 1, size: 1_000)).flatMap { reassembler.ingest($0, now: now) }
    _ = reassembler.ingest(Packetizer.packets(for: makeFrame(id: 3, size: 3_000))[0], now: now)
    #expect(reassembler.expire(now: now) == [.nack(frameID: 2, fragments: [])])
}

@Test func retransmittedFragmentCompletesFrame() {
    let frame = makeFrame(id: 1, size: 3_000)
    let packets = Packetizer.packets(for: frame)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    _ = reassembler.ingest(packets[0], now: now)
    _ = reassembler.ingest(packets[2], now: now)
    #expect(!nacks(reassembler.expire(now: now)).isEmpty)
    #expect(reassembler.ingest(packets[1], now: now + .milliseconds(12)) == [.frame(frame)])
}

@Test func ignoresFragmentCountMismatch() {
    let frame = makeFrame(id: 1, size: 3_000)
    let packets = Packetizer.packets(for: frame)
    let bogus = VideoPacket(
        header: VideoPacketHeader(isKeyframe: false, frameID: 1, fragmentIndex: 1, fragmentCount: 2, captureTimestamp: 0),
        payload: Data([0xDE, 0xAD])
    )
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    #expect(reassembler.ingest(packets[0], now: now).isEmpty)
    #expect(reassembler.ingest(bogus, now: now).isEmpty)
    #expect(reassembler.ingest(packets[1], now: now).isEmpty)
    #expect(reassembler.ingest(packets[2], now: now) == [.frame(frame)])
}

@Test func ignoresPacketsForAlreadyDeliveredOrOlderFrames() {
    let frame1 = makeFrame(id: 1, size: 1_000)
    let frame5 = makeFrame(id: 5, size: 1_000)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    #expect(reassembler.ingest(Packetizer.packets(for: frame5)[0], now: now) == [.frame(frame5)])
    #expect(reassembler.ingest(Packetizer.packets(for: frame5)[0], now: now).isEmpty)
    #expect(reassembler.ingest(Packetizer.packets(for: frame1)[0], now: now).isEmpty)
    #expect(reassembler.expire(now: now + .seconds(1)).isEmpty)
}

@Test func boundsInFlightFramesDroppingOldest() {
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    for id in UInt32(1)...64 {
        #expect(reassembler.ingest(Packetizer.packets(for: makeFrame(id: id, size: 3_000))[0], now: now).isEmpty)
    }
    let overflow = reassembler.ingest(Packetizer.packets(for: makeFrame(id: 65, size: 3_000))[0], now: now)
    #expect(overflow == [.lost(frameID: 1)])
    let expired = reassembler.expire(now: now + .seconds(1))
    #expect(expired == (UInt32(2)...65).map { .lost(frameID: $0) })
}

@Test func survivesMaximumFrameID() {
    let frame = makeFrame(id: .max, size: 2_000)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    let events = Packetizer.packets(for: frame).flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame)])
    #expect(reassembler.ingest(Packetizer.packets(for: makeFrame(id: 0, size: 10))[0], now: now).isEmpty)
}

@Test func reassemblerRejectsNonLastFragmentWithWrongLength() {
    let frame = makeFrame(id: 1, size: 3_000)
    let packets = Packetizer.packets(for: frame)
    let short = VideoPacket(header: packets[0].header, payload: packets[0].payload.prefix(10))
    let oversizedLast = VideoPacket(header: packets[2].header, payload: Data(count: WireConstants.maxVideoPayload + 1))
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    #expect(reassembler.ingest(short, now: now).isEmpty)
    #expect(reassembler.ingest(oversizedLast, now: now).isEmpty)
    #expect(reassembler.expire(now: now + .seconds(1)).isEmpty)
    let events = packets.flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame)])
}

@Test func reassemblerHonorsCustomPayloadSize() {
    let frame = makeFrame(id: 1, size: 25)
    var reassembler = Reassembler(maxPayload: 10)
    let now = ContinuousClock.now
    let events = Packetizer.packets(for: frame, maxPayload: 10).reversed().flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame)])
}

@Test func sealerMatchesPacketizerWireFormat() throws {
    let key = SymmetricKey(size: .bits256)
    let frame = makeFrame(id: 12, size: 10_000, isKeyframe: true)
    var sealer = VideoDatagramSealer(cipher: SessionCipher(key: key))
    var opener = SessionOpener(key: key, requiresIncreasingCounter: true)
    let datagrams = try sealer.datagrams(for: frame)
    #expect(datagrams.allSatisfy { $0.count <= WireConstants.maxDatagramSize })
    #expect(sealer.cipher.nextCounter == UInt64(datagrams.count))
    let packets = try datagrams.map { VideoPacket(serialized: try opener.open($0)) }
    #expect(packets == Packetizer.packets(for: frame))
}

@Test func sealerReturnsNothingForEmptyFrame() throws {
    var sealer = VideoDatagramSealer(cipher: SessionCipher(key: SymmetricKey(size: .bits256)))
    #expect(try sealer.datagrams(for: makeFrame(id: 1, size: 0)).isEmpty)
    #expect(sealer.cipher.nextCounter == 0)
}

@Test func datagramOpenerReassemblesOutOfOrderDatagrams() throws {
    let key = SymmetricKey(size: .bits256)
    let frame = makeFrame(id: 4, size: 20_000)
    var sealer = VideoDatagramSealer(cipher: SessionCipher(key: key))
    var opener = VideoDatagramOpener(opener: SessionOpener(key: key))
    var generator = SeededGenerator(seed: 0xBEEF)
    let datagrams = try sealer.datagrams(for: frame).shuffled(using: &generator)
    let now = ContinuousClock.now
    var events: [ReassemblyEvent] = []
    for datagram in datagrams {
        events += try opener.ingest(datagram, now: now)
    }
    #expect(events == [.frame(frame)])
}

@Test func datagramOpenerRejectsTamperedDatagramAndIgnoresMalformedPlaintext() throws {
    let key = SymmetricKey(size: .bits256)
    var sealer = VideoDatagramSealer(cipher: SessionCipher(key: key))
    var cipher = SessionCipher(key: key)
    var opener = VideoDatagramOpener(opener: SessionOpener(key: key))
    var tampered = try sealer.datagrams(for: makeFrame(id: 1, size: 100))[0]
    tampered[tampered.startIndex + 20] ^= 0xFF
    #expect(throws: SecurityError.authenticationFailed) { try opener.ingest(tampered, now: .now) }
    _ = try cipher.seal(Data())
    #expect(try opener.ingest(cipher.seal(Data([0x02, 0x00])), now: .now).isEmpty)
    #expect(opener.expire(now: .now + .seconds(1)).isEmpty)
}

@Test func packetizerAndSealerAcceptFramesUpToFragmentCap() throws {
    let cap = WireConstants.maxFragmentsPerFrame
    let atCap = makeFrame(id: 1, size: cap)
    let aboveCap = makeFrame(id: 2, size: cap + 1)
    #expect(Packetizer.packets(for: atCap, maxPayload: 1).count == cap)
    #expect(Packetizer.packets(for: aboveCap, maxPayload: 1).isEmpty)
    var sealer = VideoDatagramSealer(cipher: SessionCipher(key: SymmetricKey(size: .bits256)), maxPayload: 1)
    #expect(try sealer.datagrams(for: atCap).count == cap)
    #expect(try sealer.datagrams(for: aboveCap).isEmpty)
}

@Test func reassemblerDeliversFrameAtFragmentCap() {
    let frame = makeFrame(id: 1, size: WireConstants.maxFragmentsPerFrame)
    var reassembler = Reassembler(maxPayload: 1)
    let now = ContinuousClock.now
    let events = Packetizer.packets(for: frame, maxPayload: 1).flatMap { reassembler.ingest($0, now: now) }
    #expect(events == [.frame(frame)])
}

@Test func reassemblerIgnoresFragmentCountAboveCap() {
    let count = UInt16(WireConstants.maxFragmentsPerFrame + 1)
    let packet = VideoPacket(
        header: VideoPacketHeader(isKeyframe: false, frameID: 1, fragmentIndex: count - 1, fragmentCount: count, captureTimestamp: 0),
        payload: Data([1])
    )
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    #expect(reassembler.ingest(packet, now: now).isEmpty)
    #expect(reassembler.expire(now: now + .seconds(1)).isEmpty)
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
