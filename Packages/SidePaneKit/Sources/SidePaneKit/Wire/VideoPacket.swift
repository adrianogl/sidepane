import Foundation

public struct VideoPacket: Equatable, Sendable {
    public let header: VideoPacketHeader
    public let payload: Data

    public init(header: VideoPacketHeader, payload: Data) {
        self.header = header
        self.payload = payload
    }

    public func serialized() -> Data {
        var data = Data(count: WireConstants.videoHeaderSize + payload.count)
        data.withUnsafeMutableBytes { bytes in
            header.write(to: bytes)
            payload.withUnsafeBytes { source in
                UnsafeMutableRawBufferPointer(rebasing: bytes[WireConstants.videoHeaderSize...]).copyMemory(from: source)
            }
        }
        return data
    }

    public init?(serialized data: Data) {
        guard let header = data.withUnsafeBytes({ VideoPacketHeader(serialized: $0) }) else { return nil }
        self.header = header
        payload = Data(data.dropFirst(WireConstants.videoHeaderSize))
    }
}
