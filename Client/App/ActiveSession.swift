import Network

struct ActiveSession {
    let host: SavedHost
    let endpoint: NWEndpoint
    var fallbackEndpoints: [NWEndpoint] = []
    var route: [NWEndpoint] = []
}
