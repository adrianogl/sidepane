import CoreGraphics
import Foundation
import SidePaneKit

enum HostConnectionEvent {
    case pairingCode(code: String, hostName: String)
    case paired(SavedHost, HostAddress?)
    case streaming(SavedHost, HostAddress?, videoSize: CGSize)
    case hostDetails(fingerprint: String, modelName: String, tailscaleName: String, artwork: Data)
    case camera(CameraStatus)
    case audio(isOn: Bool, notice: String?)
    case audioChoice(Bool)
    case clipboardSync(Bool)
    case clipboard(ClipboardItem)
    case failed(ConnectionFailure)
}
