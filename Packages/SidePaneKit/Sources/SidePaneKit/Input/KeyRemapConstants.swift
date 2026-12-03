enum KeyRemapConstants {
    static let optionUsages: Set<UInt16> = [0xE2, 0xE6]
    static let commandUsage: UInt16 = 0xE3
    static let commandOptionSwap: [UInt16: UInt16] = [0xE2: 0xE3, 0xE3: 0xE2, 0xE6: 0xE7, 0xE7: 0xE6]
    static let commandAliasUsages: Set<UInt16> = [0x2B, 0x2C]
}
