import CoreGraphics
import Foundation

enum HostConnectionEvent {
    case pairingCode(code: String, hostName: String)
    case paired(SavedHost, HostAddress?)
    case streaming(SavedHost, HostAddress?, videoSize: CGSize)
    case hostDetails(fingerprint: String, modelName: String, tailscaleName: String, artwork: Data)
    case failed(ConnectionFailure)
}
