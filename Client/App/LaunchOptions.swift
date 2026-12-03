import Foundation

enum LaunchOptions {
    static var autoConnectAddress: HostAddress? {
        UserDefaults.standard.string(forKey: AppConstants.autoConnectArgument).flatMap { HostAddress(parsing: $0) }
    }

    static var autoAcceptPairing: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: AppConstants.autoAcceptPairingArgument)
        #else
        false
        #endif
    }

    static var mockHostListDirectory: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: AppConstants.mockHostListArgument)
        #else
        nil
        #endif
    }

    static var showTelemetryHUD: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: AppConstants.showTelemetryHUDArgument)
        #else
        false
        #endif
    }
}
