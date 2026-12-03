import Network
import SidePaneKit

struct DiscoveredHost: Hashable {
    let name: String
    let fingerprint: String?
    let endpoint: NWEndpoint
    let wiredAddress: IPv4Address?
    let modelName: String?

    init(name: String, fingerprint: String?, endpoint: NWEndpoint, wiredAddress: IPv4Address?, modelName: String?) {
        self.name = name
        self.fingerprint = fingerprint
        self.endpoint = endpoint
        self.wiredAddress = wiredAddress
        self.modelName = modelName
    }

    init?(result: NWBrowser.Result) {
        guard case let .service(name, _, _, _) = result.endpoint else { return nil }
        self.name = name
        endpoint = result.endpoint
        guard case let .bonjour(record) = result.metadata else {
            fingerprint = nil
            wiredAddress = nil
            modelName = nil
            return
        }
        fingerprint = record[SidePaneConstants.fingerprintTXTKey]
        modelName = record[SidePaneConstants.modelTXTKey]
        wiredAddress = record[SidePaneConstants.wiredAddressTXTKey].flatMap(IPv4Address.init)
    }

    func wiredEndpoint(reachableFrom subnet: WiFiSubnet?) -> NWEndpoint? {
        guard let wiredAddress, subnet?.contains(wiredAddress) == true,
              let port = NWEndpoint.Port(rawValue: SidePaneConstants.controlPort) else { return nil }
        return .hostPort(host: .ipv4(wiredAddress), port: port)
    }
}
