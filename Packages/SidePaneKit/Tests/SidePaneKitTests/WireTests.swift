import Foundation
import Testing
@testable import SidePaneKit

@Test func wireConstantsMatchContract() {
    #expect(WireConstants.maxDatagramSize == 1200)
    #expect(WireConstants.sealedOverhead == 28)
    #expect(WireConstants.videoHeaderSize == 18)
    #expect(WireConstants.maxVideoPayload == 1154)
    #expect(WireConstants.wireVersion == 1)
    #expect(WireConstants.frameExpiry == .milliseconds(100))
    #expect(WireConstants.maxFragmentsPerFrame == 2048)
}

@Test func headerSerializesBigEndianKnownVector() {
    let header = VideoPacketHeader(
        isKeyframe: true,
        frameID: 0x0102_0304,
        fragmentIndex: 0x0506,
        fragmentCount: 0x0708,
        captureTimestamp: 0x090A_0B0C_0D0E_0F10
    )
    let packet = VideoPacket(header: header, payload: Data([0xAA, 0xBB]))
    let expected: [UInt8] = [
        0x01, 0x01,
        0x01, 0x02, 0x03, 0x04,
        0x05, 0x06,
        0x07, 0x08,
        0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10,
        0xAA, 0xBB,
    ]
    #expect([UInt8](packet.serialized()) == expected)
}

@Test(arguments: [true, false])
func packetRoundTrips(isKeyframe: Bool) {
    let header = VideoPacketHeader(
        isKeyframe: isKeyframe,
        frameID: 42,
        fragmentIndex: 3,
        fragmentCount: 7,
        captureTimestamp: 123_456_789_000
    )
    let packet = VideoPacket(header: header, payload: Data((0..<100).map { UInt8($0) }))
    #expect(VideoPacket(serialized: packet.serialized()) == packet)
}

@Test func packetRoundTripsWithEmptyPayload() {
    let header = VideoPacketHeader(isKeyframe: false, frameID: 1, fragmentIndex: 0, fragmentCount: 1, captureTimestamp: 0)
    let packet = VideoPacket(header: header, payload: Data())
    #expect(VideoPacket(serialized: packet.serialized()) == packet)
}

@Test func packetParsesFromDataSlice() {
    let header = VideoPacketHeader(isKeyframe: false, frameID: 9, fragmentIndex: 0, fragmentCount: 1, captureTimestamp: 5)
    let packet = VideoPacket(header: header, payload: Data([1, 2, 3]))
    let padded = Data([0xFF, 0xFF]) + packet.serialized()
    #expect(VideoPacket(serialized: padded.dropFirst(2)) == packet)
}

@Test func packetRejectsShortBuffer() {
    #expect(VideoPacket(serialized: Data(repeating: 0x01, count: 17)) == nil)
    #expect(VideoPacket(serialized: Data()) == nil)
}

@Test func packetRejectsWrongVersion() {
    var bytes = [UInt8](validSerializedPacket())
    bytes[0] = 2
    #expect(VideoPacket(serialized: Data(bytes)) == nil)
}

@Test func packetRejectsZeroFragmentCount() {
    var bytes = [UInt8](validSerializedPacket())
    bytes[6] = 0
    bytes[7] = 0
    bytes[8] = 0
    bytes[9] = 0
    #expect(VideoPacket(serialized: Data(bytes)) == nil)
}

@Test func packetRejectsFragmentIndexOutOfRange() {
    var bytes = [UInt8](validSerializedPacket())
    bytes[6] = 0
    bytes[7] = 4
    bytes[8] = 0
    bytes[9] = 4
    #expect(VideoPacket(serialized: Data(bytes)) == nil)
}

private func validSerializedPacket() -> Data {
    let header = VideoPacketHeader(isKeyframe: false, frameID: 1, fragmentIndex: 0, fragmentCount: 4, captureTimestamp: 1)
    return VideoPacket(header: header, payload: Data([1])).serialized()
}
