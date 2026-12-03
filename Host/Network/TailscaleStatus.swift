struct TailscaleStatus: Decodable {
    let node: TailscaleNode

    enum CodingKeys: String, CodingKey {
        case node = "Self"
    }
}
