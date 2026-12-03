import Foundation

public struct AudioDatagramOpener: Sendable {
    private var opener: SessionOpener

    public init(opener: SessionOpener) {
        self.opener = opener
    }

    public mutating func open(_ datagram: Data) throws -> AudioPacket? {
        let plaintext = try opener.open(datagram)
        return plaintext.withUnsafeBytes { AudioPacket(serialized: $0) }
    }
}
