import Foundation

public struct AudioPacket: Equatable, Sendable {
    public let sequence: UInt32
    public let captureTimestamp: UInt64
    public let payload: Data

    public init(sequence: UInt32, captureTimestamp: UInt64, payload: Data) {
        self.sequence = sequence
        self.captureTimestamp = captureTimestamp
        self.payload = payload
    }
}

extension AudioPacket {
    init?(serialized bytes: UnsafeRawBufferPointer) {
        guard bytes.count > WireConstants.audioHeaderSize, bytes[0] == WireConstants.wireVersion else { return nil }
        self.init(
            sequence: bytes.readBigEndian(at: 1),
            captureTimestamp: bytes.readBigEndian(at: 5),
            payload: Data(UnsafeRawBufferPointer(rebasing: bytes[WireConstants.audioHeaderSize...]))
        )
    }

    func serialized() -> Data {
        var data = Data(count: WireConstants.audioHeaderSize)
        data.withUnsafeMutableBytes { bytes in
            bytes[0] = WireConstants.wireVersion
            bytes.writeBigEndian(sequence, at: 1)
            bytes.writeBigEndian(captureTimestamp, at: 5)
        }
        data.append(payload)
        return data
    }
}
