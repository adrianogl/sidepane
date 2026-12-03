import CryptoKit
import Foundation
import Testing
@testable import SidePaneKit

@Suite struct AudioPacketTests {
    @Test func headerIsVersionSequenceAndTimestampInBigEndian() {
        let packet = AudioPacket(sequence: 0x0102_0304, captureTimestamp: 0x0A0B_0C0D_0E0F_1011, payload: Data([0xAA, 0xBB]))
        let serialized = packet.serialized()
        #expect(serialized == Data([1, 1, 2, 3, 4, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0xAA, 0xBB]))
        #expect(serialized.withUnsafeBytes { AudioPacket(serialized: $0) } == packet)
    }

    @Test func headerWithoutPayloadOrWithWrongVersionIsRejected() {
        let packet = AudioPacket(sequence: 1, captureTimestamp: 2, payload: Data([9]))
        let headerOnly = packet.serialized().prefix(WireConstants.audioHeaderSize)
        #expect(headerOnly.withUnsafeBytes { AudioPacket(serialized: $0) } == nil)
        var wrongVersion = packet.serialized()
        wrongVersion[0] = 2
        #expect(wrongVersion.withUnsafeBytes { AudioPacket(serialized: $0) } == nil)
    }

    @Test func sealedDatagramFitsTheDatagramLimit() throws {
        let key = SymmetricKey(size: .bits256)
        var sealer = AudioDatagramSealer(cipher: SessionCipher(key: key))
        let largest = AudioPacket(sequence: 0, captureTimestamp: 0, payload: Data(repeating: 1, count: WireConstants.maxAudioPayload))
        let datagram = try #require(try sealer.datagram(for: largest))
        #expect(datagram.count <= WireConstants.maxDatagramSize)
        let tooLarge = AudioPacket(sequence: 1, captureTimestamp: 0, payload: Data(repeating: 1, count: WireConstants.maxAudioPayload + 1))
        #expect(try sealer.datagram(for: tooLarge) == nil)
        #expect(try sealer.datagram(for: AudioPacket(sequence: 2, captureTimestamp: 0, payload: Data())) == nil)
    }

    @Test func openerRejectsReplayedDatagram() throws {
        let key = SymmetricKey(size: .bits256)
        var sealer = AudioDatagramSealer(cipher: SessionCipher(key: key))
        var opener = AudioDatagramOpener(opener: SessionOpener(key: key))
        let datagram = try #require(try sealer.datagram(for: AudioPacket(sequence: 5, captureTimestamp: 6, payload: Data([1, 2, 3]))))
        #expect(try opener.open(datagram)?.sequence == 5)
        #expect(throws: SecurityError.replayedCounter) { try opener.open(datagram) }
    }

    @Test func openerAcceptsReorderedDatagrams() throws {
        let key = SymmetricKey(size: .bits256)
        var sealer = AudioDatagramSealer(cipher: SessionCipher(key: key))
        var opener = AudioDatagramOpener(opener: SessionOpener(key: key))
        let first = try #require(try sealer.datagram(for: AudioPacket(sequence: 0, captureTimestamp: 0, payload: Data([1]))))
        let second = try #require(try sealer.datagram(for: AudioPacket(sequence: 1, captureTimestamp: 0, payload: Data([2]))))
        #expect(try opener.open(second)?.sequence == 1)
        #expect(try opener.open(first)?.sequence == 0)
    }
}
