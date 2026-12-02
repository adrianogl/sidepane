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
}
