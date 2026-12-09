public struct StreamTarget: Sendable, Equatable {
    public let bitRate: Int
    public let frameRate: Int32

    public init(bitRate: Int, frameRate: Int32) {
        self.bitRate = bitRate
        self.frameRate = frameRate
    }
}
