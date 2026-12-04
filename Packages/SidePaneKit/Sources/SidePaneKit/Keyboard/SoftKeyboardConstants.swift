enum SoftKeyboardConstants {
    static let usageByKey: [SoftKeyboardKey: UInt16] = [
        .tab: 0x2B, .backspace: 0x2A, .enter: 0x28,
    ]

    static let keyByCharacter: [Character: SoftKeyboardKey] = [
        "\n": .enter, "\r": .enter, "\r\n": .enter, "\t": .tab,
    ]
}
