struct HardwareReport: Decodable {
    let hardware: [HardwareEntry]

    enum CodingKeys: String, CodingKey {
        case hardware = "SPHardwareDataType"
    }
}
