import Network

struct HostTarget: Identifiable {
    let id: String
    let name: String
    let endpoint: NWEndpoint
    let origin: HostOrigin
    let savedHost: SavedHost?
    var wiredEndpoint: NWEndpoint? = nil
}
