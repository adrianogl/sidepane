import AppKit
import CoreGraphics

enum OBSLauncher {
    nonisolated(unsafe) private static var lastLaunch: Date?
    nonisolated(unsafe) private static var control: Task<Void, Never>?
    nonisolated(unsafe) private static var shutdown: Task<Void, Never>?
    nonisolated(unsafe) private static var launched: OBSLaunch?

    static func cameraTurnedOn(windowID: CGWindowID) {
        control?.cancel()
        guard let pending = shutdown else {
            start(windowID: windowID)
            return
        }
        control = Task { @MainActor in
            await pending.value
            guard !Task.isCancelled else { return }
            shutdown = nil
            start(windowID: windowID)
        }
    }

    static func cameraTurnedOff() {
        control?.cancel()
        control = nil
        guard let launch = launched else { return }
        launched = nil
        lastLaunch = nil
        let previous = shutdown
        shutdown = Task.detached {
            await previous?.value
            guard let app = await launch.app.value, !app.isTerminated else { return }
            await stopVirtualCamera(settings: launch.settings)
            await quit(app)
        }
    }

    private static func start(windowID: CGWindowID) {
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
            launched = OBSLaunch(settings: settings, app: launch(appURL))
            justLaunched = true
        }
        control = Task.detached {
            await OBSRemote.prepareVirtualCamera(settings: settings, windowID: windowID, justLaunched: justLaunched)
        }
    }

    private static func stopVirtualCamera(settings: OBSWebSocketSettings) async {
        let stop = Task { await OBSRemote.stopVirtualCamera(settings: settings) }
        let timeout = Task {
            try? await Task.sleep(for: OBSConstants.stopTimeout)
            stop.cancel()
        }
        await stop.value
        timeout.cancel()
    }

    private static func quit(_ app: NSRunningApplication) async {
        app.terminate()
        if await waitForExit(app) {
            NSLog("SidePane: closed OBS")
            return
        }
        app.forceTerminate()
        if await waitForExit(app) {
            NSLog("SidePane: forced OBS to close")
        } else {
            NSLog("SidePane: OBS did not close")
        }
    }

    private static func waitForExit(_ app: NSRunningApplication) async -> Bool {
        let deadline = Date().addingTimeInterval(OBSConstants.quitTimeout)
        while Date() < deadline, !app.isTerminated {
            try? await Task.sleep(for: OBSConstants.quitPollInterval)
        }
        return app.isTerminated
    }

    private static func launch(_ appURL: URL) -> Task<NSRunningApplication?, Never> {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = OBSConstants.launchArguments
        configuration.activates = false
        lastLaunch = Date()
        return Task {
            await withCheckedContinuation { continuation in
                NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { app, error in
                    if let error {
                        NSLog("SidePane: could not open OBS: %@", String(describing: error))
                    } else {
                        NSLog("SidePane: opened OBS")
                    }
                    continuation.resume(returning: app)
                }
            }
        }
    }
}
