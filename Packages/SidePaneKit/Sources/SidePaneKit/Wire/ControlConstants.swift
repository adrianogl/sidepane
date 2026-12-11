public enum ControlConstants {
    public static let lengthPrefixByteCount = 4
    public static let maxFrameLength = 64 * 1024
    public static let maxFieldLength = Int(UInt16.max)
    public static let maxTextByteCount = 1024
    public static let maxSecretTextCharacters = 128
    public static let displayDimensionRange: ClosedRange<UInt16> = 640...8192
    public static let displayScaleRange: ClosedRange<UInt8> = 1...3
    public static let videoDimensionRange: ClosedRange<UInt16> = 320...8192
    public static let videoAspectTolerance = 0.01
    public static let maxAppUsageCount = 128
    public static let maxAppNameByteCount = 128
    public static let maxAppIconByteCount = 8 * 1024
    public static let maxOtherDeviceNames = 16
    public static let maxDeviceNameCharacters = 64
    public static let maxMediaAppCount = 16
    public static let maxMediaNameByteCount = 128
    public static let preferredDisplayScales: [UInt8] = [2, 3, 1]
}
