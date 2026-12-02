import Foundation

public struct EncodedFrame: Equatable, Sendable {
    public let frameID: UInt32
    public let captureTimestamp: UInt64
    public let isKeyframe: Bool
    public let data: Data

    public init(frameID: UInt32, captureTimestamp: UInt64, isKeyframe: Bool, data: Data) {
        self.frameID = frameID
        self.captureTimestamp = captureTimestamp
        self.isKeyframe = isKeyframe
        self.data = data
    }
}
