public struct ClientDisplay: Sendable, Equatable, Hashable {
    public let pixelWidth: UInt16
    public let pixelHeight: UInt16
    public let scale: UInt8

    public init(pixelWidth: UInt16, pixelHeight: UInt16, scale: UInt8) {
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.scale = scale
    }

    public var isValid: Bool {
        ControlConstants.displayDimensionRange.contains(pixelWidth)
            && ControlConstants.displayDimensionRange.contains(pixelHeight)
            && pixelWidth.isMultiple(of: 2)
            && pixelHeight.isMultiple(of: 2)
            && ControlConstants.displayScaleRange.contains(scale)
            && pixelWidth.isMultiple(of: UInt16(scale))
            && pixelHeight.isMultiple(of: UInt16(scale))
    }
}
