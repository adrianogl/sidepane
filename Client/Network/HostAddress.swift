import Foundation
import Network
import SidePaneKit

struct HostAddress: Codable, Hashable {
    let host: String
    let port: UInt16

    init(host: String, port: UInt16 = SidePaneConstants.controlPort) {
        self.host = host
        self.port = port
    }

    init?(parsing text: String, defaultPort: UInt16 = SidePaneConstants.controlPort) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: ":")
        if parts.count == 2, let port = UInt16(parts[1]) {
            self.init(host: String(parts[0]), port: port)
            return
        }
        self.init(host: trimmed, port: defaultPort)
    }

    init?(endpoint: NWEndpoint?) {
        guard case let .hostPort(host, port) = endpoint else { return nil }
        switch host {
        case let .name(name, _): self.init(host: name, port: port.rawValue)
        case let .ipv4(address): self.init(host: "\(address)", port: port.rawValue)
        case let .ipv6(address): self.init(host: "\(address)", port: port.rawValue)
        @unknown default: return nil
        }
    }

    var endpoint: NWEndpoint {
        .hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port) ?? .any)
    }

    var isTailscale: Bool {
        if host.lowercased().hasSuffix(NetworkConstants.tailscaleSuffix) { return true }
        if host.lowercased().hasPrefix(NetworkConstants.tailscaleIPv6Prefix) { return true }
        guard let address = IPv4Address(host) else { return false }
        let octets = address.rawValue
        return octets[0] == NetworkConstants.tailscaleFirstOctet
            && octets[1] & NetworkConstants.tailscaleSecondOctetMask == NetworkConstants.tailscaleSecondOctetPrefix
    }
}
