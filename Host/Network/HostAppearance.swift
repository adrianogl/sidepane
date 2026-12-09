import Foundation

enum HostAppearance {
    static let changedNotification = Notification.Name("AppleInterfaceThemeChangedNotification")

    static var isDark: Bool {
        let key = "AppleInterfaceStyle" as CFString
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        return (CFPreferencesCopyAppValue(key, kCFPreferencesAnyApplication) as? String) == "Dark"
    }
}
