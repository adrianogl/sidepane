import Foundation

enum OBSConstants {
    static let bundleIdentifier = "com.obsproject.obs-studio"
    static let collectionName = "SidePane"
    static let sceneName = "Câmera do iPad"
    static let sourceName = "Janela da câmera do iPad"
    static let captureInputKind = "screen_capture"
    static let windowCaptureType = 1
    static let noWindow = 0
    static let boundsScaleInner = "OBS_BOUNDS_SCALE_INNER"
    static let alignTopLeft = 5
    static let boundsAlignCenter = 0
    static let launchGuardInterval: TimeInterval = 10
    static let webSocketDirectory = "obs-studio/plugin_config/obs-websocket"
    static let webSocketConfigFileName = "config.json"
    static let webSocketHost = "127.0.0.1"
    static let webSocketDefaultPort = 4455
    static let webSocketPasswordLength = 16
    static let webSocketPasswordAlphabet = Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    static let rpcVersion = 1
    static let noEventSubscriptions = 0
    static let opHello = 0
    static let opIdentify = 1
    static let opIdentified = 2
    static let opRequest = 6
    static let opRequestResponse = 7
    static let controlTimeout: TimeInterval = 30
    static let windowWaitTimeout: TimeInterval = 5
    static let controlRetryInterval: Duration = .seconds(1)
    static let collectionSwitchDelay: Duration = .seconds(2)
    static let virtualCameraWarmUp: Duration = .seconds(3)
    static let virtualCameraCheckDelay: Duration = .seconds(1)
    static let stopTimeout: Duration = .seconds(3)
    static let quitTimeout: TimeInterval = 10
    static let quitPollInterval: Duration = .milliseconds(250)
    static let windowListPollInterval: Duration = .milliseconds(250)
    static let windowListSettleDelay: Duration = .milliseconds(500)
    static let launchArguments = [
        "--minimize-to-tray",
        "--disable-missing-files-check"
    ]
}
