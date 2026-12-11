import Foundation

public enum ControlMessage: Sendable, Equatable {
    case pairRequest(deviceID: UUID, deviceName: String, publicKey: Data, commitment: Data)
    case pairResponse(hostName: String, publicKey: Data, hostPairNonce: Data)
    case pairReveal(clientPairNonce: Data)
    case pairConfirm(accepted: Bool)
    case hello(protocolVersion: UInt16, deviceID: UUID, deviceName: String, clientNonce: Data, videoPort: UInt16, display: ClientDisplay, isAutomatic: Bool, role: SessionRole, video: VideoSize = .unspecified)
    case helloAck(hostNonce: Data, hostFingerprint: String, displayWidth: UInt16, displayHeight: UInt16, video: VideoSize = .unspecified)
    case ping(clientTime: UInt64)
    case pong(clientTime: UInt64, hostTime: UInt64)
    case keyframeRequest
    case input(InputEvent)
    case bye(ByeReason, deviceName: String = "")
    case lossReport(received: UInt32, lost: UInt32)
    case key(usage: UInt16, isDown: Bool)
    case nack(frameID: UInt32, fragments: [UInt16])
    case hostDetails(modelName: String, tailscaleName: String, artwork: Data)
    case cameraOn(videoPort: UInt16)
    case cameraOff
    case cameraStatus(CameraStatus)
    case cameraKeyframeRequest
    case audioRequest(enabled: Bool)
    case audioStatus(enabled: Bool, port: UInt16)
    case audioUnavailable
    case clipboardOffer(transferID: UInt32, kind: ClipboardKind, totalLength: UInt32)
    case clipboardChunk(transferID: UInt32, offset: UInt32, data: Data)
    case clipboardSync(enabled: Bool)
    case displayChange(sequence: UInt16, display: ClientDisplay, video: VideoSize = .unspecified)
    case displayChanged(sequence: UInt16, displayWidth: UInt16, displayHeight: UInt16, video: VideoSize = .unspecified)
    case micOn(port: UInt16)
    case micOff(reason: MicOffReason)
    case micStatus(MicStatus)
    case text(String)
    case trackpadRequest(enabled: Bool)
    case trackpadStatus(connected: Bool)
    case hostAppearance(isDark: Bool)
    case hostStats(HostStreamStats)
    case hostSettings(HostSettings)
    case changeHostSetting(HostSettingChange)
    case openMacSettings(MacSettingsPane)
    case appUsageRequest
    case appUsage([AppUsage])
    case appIcon(pid: Int32, icon: Data)
    case quitApp(pid: Int32)
    case forgetOtherDevices
    case mediaUsage(MacMediaUsage)
    case useMicAsMacDefault
    case secretText(String)
    case secretTextResult(SecretTextResult)
}
