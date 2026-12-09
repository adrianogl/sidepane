public enum ProfileConstants {
    public static let tailscaleHostSuffix = ".ts.net"
    public static let tailscaleIPv4FirstOctet: UInt8 = 100
    public static let tailscaleIPv4SecondOctetRange: ClosedRange<UInt8> = 64...127
    public static let tailscaleIPv6Prefix = "fd7a:115c:a1e0:"
    public static let ipv4OctetCount = 4
    public static let scopeSeparator: Character = "%"
    public static let degradeLossRatio = 0.02
    public static let recoverLossRatio = 0.005
    public static let recoverSampleCount = 5
    public static let minLossSampleFrames = 60
    public static let qualityBitRateFactors = [1.0, 0.6, 0.35]
    public static let degradedFrameRate: Int32 = 30
    public static let smoothMaxBitRate = 15_000_000
    public static let sharpMinBitRate = 25_000_000
    public static let sharpMaxBitRate = 40_000_000
    public static let qualityStepDownNanoseconds: UInt64 = 4_000_000_000
    public static let qualityRecoveryBaseNanoseconds: UInt64 = 10_000_000_000
    public static let qualityRecoveryMaxNanoseconds: UInt64 = 120_000_000_000
}
