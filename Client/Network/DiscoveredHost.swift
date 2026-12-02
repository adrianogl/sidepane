import Network
import SidePaneKit

struct DiscoveredHost: Hashable {
    let name: String
    let fingerprint: String?
    let endpoint: NWEndpoint

    init?(result: NWBrowser.Result) {
        guard case let .service(name, _, _, _) = result.endpoint else { return nil }
        self.name = name
        endpoint = result.endpoint
        guard case let .bonjour(record) = result.metadata else {
            fingerprint = nil
            return
        }
        fingerprint = record[SidePaneConstants.fingerprintTXTKey]
    }
}
