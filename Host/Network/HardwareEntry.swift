struct HardwareEntry: Decodable {
    let machineName: String?

    enum CodingKeys: String, CodingKey {
        case machineName = "machine_name"
    }
}
