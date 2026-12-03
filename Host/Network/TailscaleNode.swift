struct TailscaleNode: Decodable {
    let dnsName: String

    enum CodingKeys: String, CodingKey {
        case dnsName = "DNSName"
    }
}
