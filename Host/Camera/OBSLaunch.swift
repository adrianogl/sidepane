import AppKit

struct OBSLaunch {
    let settings: OBSWebSocketSettings
    let app: Task<NSRunningApplication?, Never>
}
