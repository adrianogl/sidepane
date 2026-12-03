import AppKit
import CoreGraphics

enum OBSLauncher {
    nonisolated(unsafe) private static var lastLaunch: Date?
    nonisolated(unsafe) private static var control: Task<Void, Never>?

    static func cameraTurnedOn(windowID: CGWindowID) {
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: OBSConstants.bundleIdentifier) else { return }
        let isRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: OBSConstants.bundleIdentifier).isEmpty
        let isStarting = lastLaunch.map { Date().timeIntervalSince($0) < OBSConstants.launchGuardInterval } ?? false
        let settings: OBSWebSocketSettings
        let justLaunched: Bool
        if isRunning || isStarting {
            guard let current = OBSWebSocketConfig.read(), current.isEnabled else {
                NSLog("SidePane: OBS is open without its WebSocket server, leaving it as is")
                return
            }
            settings = current
            justLaunched = isStarting
        } else {
            do {
                settings = try OBSWebSocketConfig.enable()
            } catch {
                NSLog("SidePane: could not prepare OBS: %@", String(describing: error))
                return
            }
            launch(appURL)
            justLaunched = true
        }
        control?.cancel()
        control = Task.detached {
            await OBSRemote.prepareVirtualCamera(settings: settings, windowID: windowID, justLaunched: justLaunched)
        }
    }

    static func cameraTurnedOff() {
        control?.cancel()
        control = nil
    }

    private static func launch(_ appURL: URL) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = OBSConstants.launchArguments
        configuration.activates = false
        lastLaunch = Date()
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
            if let error {
                NSLog("SidePane: could not open OBS: %@", String(describing: error))
            } else {
                NSLog("SidePane: opened OBS")
            }
        }
    }
}
