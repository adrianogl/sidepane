import Foundation

enum OBSConstants {
    static let bundleIdentifier = "com.obsproject.obs-studio"
    static let collectionName = "SidePane"
    static let sceneName = "Câmera do iPad"
    static let sourceName = "Vídeo da câmera do iPad"
    static let legacySourceName = "Janela da câmera do iPad"
    static let mediaInputKind = "ffmpeg_source"
    static let mediaInputSettings: [String: Any] = [
        "is_local_file": false,
        "input": CameraConstants.localStreamURL,
        "input_format": "mpegts",
        "buffering_mb": 0,
        "hw_decode": true,
        "close_when_inactive": false,
        "restart_on_activate": false,
        "clear_on_media_end": false,
        "ffmpeg_options": "fflags=nobuffer+discardcorrupt probesize=262144 analyzeduration=100000 fpsprobesize=0 max_delay=0"
    ]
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
    static let controlRetryInterval: Duration = .seconds(1)
    static let collectionSwitchDelay: Duration = .seconds(2)
    static let virtualCameraWarmUp: Duration = .seconds(3)
    static let virtualCameraCheckDelay: Duration = .seconds(1)
    static let stopTimeout: Duration = .seconds(3)
    static let quitTimeout: TimeInterval = 10
    static let quitPollInterval: Duration = .milliseconds(250)
    static let launchArguments = [
        "--minimize-to-tray",
        "--disable-missing-files-check"
    ]
}
