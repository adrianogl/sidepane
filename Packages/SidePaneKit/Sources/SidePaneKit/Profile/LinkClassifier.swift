public enum LinkClassifier {
    public static func kind(forHost host: String) -> LinkKind {
        let address = host.lowercased().split(separator: ProfileConstants.scopeSeparator, maxSplits: 1).first.map(String.init) ?? ""
        if address.hasSuffix(ProfileConstants.tailscaleHostSuffix) || address.hasPrefix(ProfileConstants.tailscaleIPv6Prefix) {
            return .tailscale
        }
        return isTailscaleIPv4(address) ? .tailscale : .lan
    }

    private static func isTailscaleIPv4(_ address: String) -> Bool {
        let octets = address.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
        guard octets.count == ProfileConstants.ipv4OctetCount,
              address.split(separator: ".", omittingEmptySubsequences: false).count == ProfileConstants.ipv4OctetCount else { return false }
        return octets[0] == ProfileConstants.tailscaleIPv4FirstOctet && ProfileConstants.tailscaleIPv4SecondOctetRange.contains(octets[1])
    }
}
