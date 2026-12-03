import Network
import UIKit

struct HostTarget: Identifiable {
    let id: String
    let name: String
    let endpoint: NWEndpoint
    let origin: HostOrigin
    let savedHost: SavedHost?
    var wiredEndpoint: NWEndpoint? = nil
    var tailscaleEndpoint: NWEndpoint? = nil
    var modelName: String? = nil
    var artwork: UIImage? = nil
    var isAvailable = true
}
