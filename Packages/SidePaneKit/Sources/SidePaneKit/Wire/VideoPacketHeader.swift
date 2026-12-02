public struct VideoPacketHeader: Equatable, Sendable {
    public let version: UInt8
    public let isKeyframe: Bool
    public let frameID: UInt32
    public let fragmentIndex: UInt16
    public let fragmentCount: UInt16
    public let captureTimestamp: UInt64

    public init(
        version: UInt8 = WireConstants.wireVersion,
        isKeyframe: Bool,
        frameID: UInt32,
        fragmentIndex: UInt16,
        fragmentCount: UInt16,
        captureTimestamp: UInt64
    ) {
        self.version = version
        self.isKeyframe = isKeyframe
        self.frameID = frameID
        self.fragmentIndex = fragmentIndex
        self.fragmentCount = fragmentCount
        self.captureTimestamp = captureTimestamp
    }
}

extension VideoPacketHeader {
    init?(serialized bytes: UnsafeRawBufferPointer) {
        guard bytes.count >= WireConstants.videoHeaderSize else { return nil }
        let version = bytes[0]
        guard version == WireConstants.wireVersion else { return nil }
        let fragmentIndex: UInt16 = bytes.readBigEndian(at: 6)
        let fragmentCount: UInt16 = bytes.readBigEndian(at: 8)
        guard fragmentCount > 0, fragmentIndex < fragmentCount else { return nil }
        self.init(
            version: version,
            isKeyframe: bytes[1] & WireConstants.keyframeFlag != 0,
            frameID: bytes.readBigEndian(at: 2),
            fragmentIndex: fragmentIndex,
            fragmentCount: fragmentCount,
            captureTimestamp: bytes.readBigEndian(at: 10)
        )
    }

    func write(to bytes: UnsafeMutableRawBufferPointer) {
        bytes[0] = version
        bytes[1] = isKeyframe ? WireConstants.keyframeFlag : 0
        bytes.writeBigEndian(frameID, at: 2)
        bytes.writeBigEndian(fragmentIndex, at: 6)
        bytes.writeBigEndian(fragmentCount, at: 8)
        bytes.writeBigEndian(captureTimestamp, at: 10)
    }
}
