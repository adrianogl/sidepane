import Network
import SidePaneKit

struct DiscoveredHost: Hashable {
    let name: String
    let fingerprint: String?
    let endpoint: NWEndpoint
    let wiredEndpoint: NWEndpoint?
    let modelName: String?

    init?(result: NWBrowser.Result) {
        guard case let .service(name, _, _, _) = result.endpoint else { return nil }
        self.name = name
        endpoint = result.endpoint
        guard case let .bonjour(record) = result.metadata else {
            fingerprint = nil
            wiredEndpoint = nil
            modelName = nil
            return
        }
        fingerprint = record[SidePaneConstants.fingerprintTXTKey]
        modelName = record[SidePaneConstants.modelTXTKey]
        wiredEndpoint = record[SidePaneConstants.wiredAddressTXTKey]
            .flatMap(IPv4Address.init)
            .flatMap { address in
                NWEndpoint.Port(rawValue: SidePaneConstants.controlPort).map { .hostPort(host: .ipv4(address), port: $0) }
            }
    }
}
