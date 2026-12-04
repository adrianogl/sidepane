import Foundation

public struct VideoDatagramOpener: Sendable {
    private var opener: SessionOpener
    private var reassembler: Reassembler

    public init(opener: SessionOpener, reassembler: Reassembler = Reassembler()) {
        self.opener = opener
        self.reassembler = reassembler
    }

    public var sessionOpener: SessionOpener { opener }

    public mutating func ingest(_ datagram: Data, now: ContinuousClock.Instant) throws -> [ReassemblyEvent] {
        let plaintext = try opener.open(datagram)
        return plaintext.withUnsafeBytes { bytes in
            guard let header = VideoPacketHeader(serialized: bytes) else { return [] }
            let payload = UnsafeRawBufferPointer(rebasing: bytes[WireConstants.videoHeaderSize...])
            return reassembler.ingest(header: header, payload: payload, now: now)
        }
    }

    public mutating func expire(now: ContinuousClock.Instant) -> [ReassemblyEvent] {
        reassembler.expire(now: now)
    }
}
