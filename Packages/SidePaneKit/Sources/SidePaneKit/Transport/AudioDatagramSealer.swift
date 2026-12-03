import Foundation

public struct AudioDatagramSealer: Sendable {
    public private(set) var cipher: SessionCipher

    public init(cipher: SessionCipher) {
        self.cipher = cipher
    }

    public mutating func datagram(for packet: AudioPacket) throws -> Data? {
        guard !packet.payload.isEmpty, packet.payload.count <= WireConstants.maxAudioPayload else { return nil }
        return try cipher.seal(packet.serialized())
    }
}
