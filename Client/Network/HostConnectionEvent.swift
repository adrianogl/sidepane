import AVFoundation
import CoreGraphics
import Foundation
import SidePaneKit

enum HostConnectionEvent {
    case pairingCode(code: String, hostName: String)
    case paired(SavedHost, HostAddress?)
    case streaming(SavedHost, HostAddress?, displaySize: CGSize)
    case hostDetails(fingerprint: String, modelName: String, tailscaleName: String, artwork: Data)
    case camera(CameraStatus)
    case cameraPreview(AVCaptureSession?)
    case cameraLens(CameraLens)
    case mic(MicStatus)
    case micOff(MicOffReason)
    case audio(isOn: Bool, notice: String?)
    case audioChoice(Bool)
    case clipboardSync(Bool)
    case clipboard(ClipboardItem)
    case displayChangeRequested(sequence: UInt16)
    case displayChanged(sequence: UInt16, displaySize: CGSize, videoSize: CGSize)
    case displayChangeRefused(sequence: UInt16, displaySize: CGSize)
    case trackpadReady(SavedHost)
    case trackpadStatus(connected: Bool)
    case hostAppearance(isDark: Bool)
    case hostStats(HostStreamStats)
    case hostSettings(HostSettings)
    case appUsage([AppUsage])
    case appIcon(pid: Int32, icon: Data)
    case mediaUsage(MacMediaUsage)
    case secretTextResult(SecretTextResult)
    case failed(ConnectionFailure)
}
