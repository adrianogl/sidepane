import AppKit
import SidePaneKit

enum MacSystemSettings {
    static func wirelessState() -> MacWirelessState {
        MacWirelessState(isAirDropOn: isAirDropOn(), isUniversalControlOn: isUniversalControlOn())
    }

    static func open(_ pane: MacSettingsPane) {
        guard let url = SystemConstants.settingsURLs[pane].flatMap(URL.init(string:)) else { return }
        NSLog("SidePane: opening System Settings pane %@", url.absoluteString)
        NSWorkspace.shared.open(url)
    }

    private static func isAirDropOn() -> Bool {
        let domain = SystemConstants.sharingDomain as CFString
        CFPreferencesAppSynchronize(domain)
        let mode = CFPreferencesCopyValue(SystemConstants.airDropModeKey as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? String
        return mode != SystemConstants.airDropOffMode
    }

    private static func isUniversalControlOn() -> Bool {
        let domain = SystemConstants.universalControlDomain as CFString
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        let disabled = CFPreferencesCopyValue(SystemConstants.universalControlDisableKey as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) as? Bool
        return disabled != true
    }
}
