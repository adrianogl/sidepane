extension HostTarget {
    var isPaired: Bool { savedHost != nil }

    var links: [HostLink] {
        switch origin {
        case .tailscale: [.tailscale]
        case .localNetwork: (wiredEndpoint == nil ? [.wifi] : [.wired, .wifi]) + (tailscaleEndpoint == nil ? [] : [.tailscale])
        }
    }

    var detail: String {
        [modelName, isAvailable ? origin.subtitle : nil].compactMap { $0 }.joined(separator: " · ")
    }

    var hint: String {
        guard isAvailable else { return "Não apareceu nesta rede. Veja se o Mac está ligado e com o SidePane aberto." }
        guard isPaired else { return "No Mac, abra Parear iPad ou iPhone no menu do SidePane e toque em Parear aqui." }
        switch origin {
        case .tailscale: return "Fora desta rede. Pela internet a imagem demora mais para chegar."
        case .localNetwork:
            switch (wiredEndpoint != nil, tailscaleEndpoint != nil) {
            case (true, true): return "Conecta pelo cabo de rede do Mac. Se não der, usa o Wi-Fi e depois o Tailscale."
            case (true, false): return "Conecta pelo cabo de rede do Mac. Se não der, usa o Wi-Fi."
            case (false, true): return "Conecta pelo Wi-Fi. Se não der, usa o Tailscale."
            case (false, false): return "Conecta pelo Wi-Fi."
            }
        }
    }

    var fallbackSymbol: String {
        guard let modelName else { return UIConstants.defaultMacSymbol }
        return UIConstants.macSymbols.first { modelName.hasPrefix($0.prefix) }?.symbol ?? UIConstants.defaultMacSymbol
    }
}
