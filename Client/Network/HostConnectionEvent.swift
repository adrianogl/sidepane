import CoreGraphics

enum HostConnectionEvent {
    case pairingCode(code: String, hostName: String)
    case paired(SavedHost, HostAddress?)
    case streaming(SavedHost, HostAddress?, videoSize: CGSize)
    case failed(ConnectionFailure)
}
