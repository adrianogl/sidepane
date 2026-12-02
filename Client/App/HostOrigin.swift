enum HostOrigin {
    case localNetwork
    case tailscale

    var subtitle: String {
        switch self {
        case .localNetwork: "nesta rede"
        case .tailscale: "via Tailscale"
        }
    }
}
