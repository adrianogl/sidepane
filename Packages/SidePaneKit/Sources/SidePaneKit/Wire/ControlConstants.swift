public enum ControlConstants {
    public static let lengthPrefixByteCount = 4
    public static let maxFrameLength = 64 * 1024
    public static let maxFieldLength = Int(UInt16.max)
    public static let maxTextByteCount = 1024
    public static let displayDimensionRange: ClosedRange<UInt16> = 640...8192
    public static let displayScaleRange: ClosedRange<UInt8> = 1...3
    public static let preferredDisplayScales: [UInt8] = [2, 3, 1]
}
