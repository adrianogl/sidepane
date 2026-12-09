public enum SidePaneConstants {
    public static let protocolVersion: UInt16 = 26
    public static let bonjourServiceType = "_sidepane._tcp"
    public static let controlPort: UInt16 = 52360
    public static let fingerprintTXTKey = "pk"
    public static let wiredAddressTXTKey = "wired"
    public static let modelTXTKey = "model"
    public static let maxArtworkByteCount = 60_000
    public static let fingerprintByteCount = 8
    public static let pingInterval: Duration = .seconds(1)
    public static let lossReportInterval: Duration = .seconds(1)
    public static let keyframeRequestMinInterval: Duration = .milliseconds(250)
    public static let pairingWindow: Duration = .seconds(120)
    public static let displayChangeTimeout: Duration = .seconds(5)
}
