import SidePaneKit

enum HostServerEvent: Sendable {
    case pairingCode(code: String, deviceName: String)
    case pairingEnded(paired: Bool)
    case connected(deviceName: String)
    case disconnected(endedByUser: Bool)
    case frameRate(Double)
    case listenerFailed
    case listenerReady
    case displayRequested(ClientDisplay, video: VideoSize, replacesActive: Bool)
    case displayChangeRequested(DisplayChangeRequest)
    case camera(CameraStatus)
    case audio(HostAudioState)
    case mic(HostMicState)
    case clipboard(ClipboardItem)
    case spaceShortcuts(enabled: Bool)
    case settingChanged(HostSettingChange)
}
