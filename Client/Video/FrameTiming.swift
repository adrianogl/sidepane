struct FrameTiming {
    let captureTimestamp: UInt64
    let receivedAt: UInt64
    let decodeStartedAt: UInt64
    let decodedAt: UInt64
    let enqueuedAt: UInt64
    let pixelWidth: Int
    let pixelHeight: Int
}
