import Foundation

public struct VideoDatagramSealer: Sendable {
    public private(set) var cipher: SessionCipher
    private let maxPayload: Int

    public init(cipher: SessionCipher, maxPayload: Int = WireConstants.maxVideoPayload) {
        self.cipher = cipher
        self.maxPayload = maxPayload
    }

    public mutating func datagrams(for frame: EncodedFrame) throws -> [Data] {
        try datagrams(for: frame, fragments: nil)
    }

    public mutating func datagrams(for frame: EncodedFrame, fragments: [UInt16]?) throws -> [Data] {
        let frameSize = frame.data.count
        guard frameSize > 0, maxPayload > 0 else { return [] }
        let fragmentCount = (frameSize + maxPayload - 1) / maxPayload
        guard fragmentCount <= WireConstants.maxFragmentsPerFrame else { return [] }
        let indices = fragments.map { $0.map(Int.init).filter { $0 < fragmentCount } } ?? Array(0..<fragmentCount)
        let headerSize = WireConstants.videoHeaderSize
        var datagrams: [Data] = []
        datagrams.reserveCapacity(indices.count)
        try frame.data.withUnsafeBytes { source in
            try withUnsafeTemporaryAllocation(byteCount: headerSize + maxPayload, alignment: 1) { plaintext in
                for index in indices {
                    let start = index * maxPayload
                    let length = Swift.min(maxPayload, frameSize - start)
                    VideoPacketHeader(
                        isKeyframe: frame.isKeyframe,
                        frameID: frame.frameID,
                        fragmentIndex: UInt16(index),
                        fragmentCount: UInt16(fragmentCount),
                        captureTimestamp: frame.captureTimestamp
                    ).write(to: plaintext)
                    UnsafeMutableRawBufferPointer(rebasing: plaintext[headerSize..<headerSize + length])
                        .copyMemory(from: UnsafeRawBufferPointer(rebasing: source[start..<start + length]))
                    datagrams.append(try cipher.seal(UnsafeRawBufferPointer(rebasing: plaintext[..<(headerSize + length)])))
                }
            }
        }
        return datagrams
    }
}
