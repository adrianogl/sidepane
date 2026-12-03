import CoreGraphics

struct PendingStream {
    let host: SavedHost
    let address: HostAddress?
    let videoSize: CGSize
}
