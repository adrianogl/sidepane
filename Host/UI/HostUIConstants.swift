import Foundation

enum HostUIConstants {
    static let encoderBenchmarkArgument = "encoderBenchmark"
    static let listenerFailedMessage = "O iPad e o iPhone não conseguem achar este Mac. Feche outros SidePane abertos e tente de novo."
    static let pairingWindowID = "pairing"
    static let pairingWindowTitle = "Parear iPad ou iPhone"
    static let genericDeviceName = "aparelho"
    static let pairingWindowSeconds = 120.0
    static let syntheticArgument = "synthetic"
    static let pairingWindowOpenArgument = "pairingWindowOpen"
    static let autoAcceptPairingArgument = "autoAcceptPairing"
    static let startDisplayArgument = "startDisplay"
    static let tabletProbeArgument = "tabletProbe"
    static let displayChangeDelayArgument = "displayChangeDelay"
    static let restoringSignals: [Int32] = [SIGTERM, SIGINT, SIGHUP]
    static let takeOverRetryDelays: [TimeInterval] = [1, 3]
    static let displayParkDelay: TimeInterval = 30
    static let disablesOtherDisplaysDefaultsKey = "disablesOtherDisplays"
    static let qualityModeDefaultsKey = "videoQualityMode"
    static let pairingCodeFontSize: CGFloat = 56
    static let pairingCodeTracking: CGFloat = 6
    static let pairingWindowWidth: CGFloat = 360
    static let pairingContentSpacing: CGFloat = 16
    static let pairingContentPadding: CGFloat = 24
}
