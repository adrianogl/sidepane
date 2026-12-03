enum HostLink {
    case wired
    case wifi
    case tailscale

    var title: String {
        switch self {
        case .wired: "Cabo de rede"
        case .wifi: "Wi-Fi"
        case .tailscale: "Tailscale"
        }
    }

    var systemImage: String? {
        switch self {
        case .wired: "cable.connector"
        case .wifi: "wifi"
        case .tailscale: nil
        }
    }

    var assetImage: String? {
        self == .tailscale ? UIConstants.tailscaleMarkAsset : nil
    }
}
