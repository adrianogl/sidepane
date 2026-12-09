import Foundation
import SidePaneKit

@MainActor
final class HostSettingsModel: ObservableObject {
    @Published private(set) var settings: HostSettings?
    @Published private(set) var apps: [AppUsage]?
    @Published private(set) var icons: [Int32: Data] = [:]
    @Published private(set) var mediaUsage: MacMediaUsage?

    func update(_ settings: HostSettings) {
        self.settings = settings
    }

    func updateMediaUsage(_ usage: MacMediaUsage) {
        mediaUsage = usage
    }

    func updateApps(_ apps: [AppUsage]) {
        self.apps = apps
    }

    func apply(_ change: HostSettingChange) {
        guard var settings else { return }
        switch change {
        case let .silencesDisplays(silenced):
            settings.silencesDisplays = silenced
        case let .sharesClipboard(shared):
            settings.sharesClipboard = shared
        case let .quality(mode):
            settings.quality = mode
        }
        self.settings = settings
    }

    func updateIcon(_ icon: Data, for pid: Int32) {
        icons[pid] = icon
    }

    func removeApp(pid: Int32) {
        apps?.removeAll { $0.pid == pid }
    }

    func clearApps() {
        apps = nil
    }

    func reset() {
        settings = nil
        apps = nil
        icons = [:]
        mediaUsage = nil
    }
}
