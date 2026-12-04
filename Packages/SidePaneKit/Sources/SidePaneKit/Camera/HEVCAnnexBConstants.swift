enum HEVCAnnexBConstants {
    static let nalLengthSize = 4
    static let startCode: [UInt8] = [0x00, 0x00, 0x00, 0x01]
    static let nalTypeShift: UInt8 = 1
    static let nalTypeMask: UInt8 = 0x3F
    static let accessUnitDelimiterType: UInt8 = 35
    static let accessUnitDelimiter: [UInt8] = [0x46, 0x01, 0x50]
}
