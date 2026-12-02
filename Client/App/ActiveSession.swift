import Network

struct ActiveSession {
    let host: SavedHost
    let endpoint: NWEndpoint
    var fallbackEndpoint: NWEndpoint? = nil
}
