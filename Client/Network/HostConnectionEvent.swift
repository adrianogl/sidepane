import AVFoundation
import CoreGraphics
import Foundation
import SidePaneKit

enum HostConnectionEvent {
    case pairingCode(code: String, hostName: String)
    case paired(SavedHost, HostAddress?)
    case streaming(SavedHost, HostAddress?, videoSize: CGSize)
    case hostDetails(fingerprint: String, modelName: String, tailscaleName: String, artwork: Data)
    case camera(CameraStatus)
    case cameraPreview(AVCaptureSession?)
    case mic(MicStatus)
    case micOff(MicOffReason)
    case audio(isOn: Bool, notice: String?)
    case audioChoice(Bool)
    case clipboardSync(Bool)
    case clipboard(ClipboardItem)
    case displayChangeRequested(sequence: UInt16)
    case displayChanged(sequence: UInt16, videoSize: CGSize)
    case displayChangeRefused(sequence: UInt16, videoSize: CGSize)
    case trackpadReady(SavedHost)
    case trackpadStatus(connected: Bool)
    case failed(ConnectionFailure)
}
