public struct VideoSize: Sendable, Equatable, Hashable {
    public static let unspecified = VideoSize(width: 0, height: 0)

    public let width: UInt16
    public let height: UInt16

    public init(width: UInt16, height: UInt16) {
        self.width = width
        self.height = height
    }

    public var isUnspecified: Bool { width == 0 && height == 0 }
}
