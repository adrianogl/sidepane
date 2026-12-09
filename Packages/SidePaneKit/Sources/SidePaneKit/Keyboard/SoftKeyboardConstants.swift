enum SoftKeyboardConstants {
    static let usageByKey: [SoftKeyboardKey: UInt16] = [
        .tab: 0x2B, .backspace: 0x2A, .enter: 0x28, .escape: 0x29,
        .rightArrow: 0x4F, .leftArrow: 0x50, .downArrow: 0x51, .upArrow: 0x52,
    ]

    static let keyByCharacter: [Character: SoftKeyboardKey] = [
        "\n": .enter, "\r": .enter, "\r\n": .enter, "\t": .tab,
    ]

    static let latchableModifiers: [KeyModifier] = [.function, .control, .option, .command]

    static let usageByModifier: [KeyModifier: UInt16] = [
        .function: KeyboardConstants.functionModifierUsage,
        .control: 0xE0, .shift: 0xE1, .option: 0xE2, .command: 0xE3,
    ]

    static let functionLayerUsageByKey: [SoftKeyboardKey: UInt16] = [
        .leftArrow: 0x4A, .upArrow: 0x4B, .backspace: 0x4C, .rightArrow: 0x4D, .downArrow: 0x4E,
    ]

    static let functionKeyUsages: [UInt16] = Array(0x3A...0x45)

    private static let letterBaseUsage: UInt16 = 0x04
    private static let unshiftedSymbols: [(Character, UInt16)] = [
        ("1", 0x1E), ("2", 0x1F), ("3", 0x20), ("4", 0x21), ("5", 0x22),
        ("6", 0x23), ("7", 0x24), ("8", 0x25), ("9", 0x26), ("0", 0x27),
        (" ", 0x2C), ("-", 0x2D), ("=", 0x2E), ("[", 0x2F), ("]", 0x30), ("\\", 0x31),
        (";", 0x33), ("'", 0x34), ("`", 0x35), (",", 0x36), (".", 0x37), ("/", 0x38),
    ]
    private static let shiftedSymbols: [(Character, UInt16)] = [
        ("!", 0x1E), ("@", 0x1F), ("#", 0x20), ("$", 0x21), ("%", 0x22),
        ("^", 0x23), ("&", 0x24), ("*", 0x25), ("(", 0x26), (")", 0x27),
        ("_", 0x2D), ("+", 0x2E), ("{", 0x2F), ("}", 0x30), ("|", 0x31),
        (":", 0x33), ("\"", 0x34), ("~", 0x35), ("<", 0x36), (">", 0x37), ("?", 0x38),
    ]

    static let strokeByCharacter: [Character: CharacterStroke] = {
        var strokes: [Character: CharacterStroke] = [:]
        let letters = "abcdefghijklmnopqrstuvwxyz"
        for (index, letter) in letters.enumerated() {
            let usage = letterBaseUsage + UInt16(index)
            strokes[letter] = CharacterStroke(usage: usage, needsShift: false)
            strokes[Character(letter.uppercased())] = CharacterStroke(usage: usage, needsShift: true)
        }
        for (character, usage) in unshiftedSymbols {
            strokes[character] = CharacterStroke(usage: usage, needsShift: false)
        }
        for (character, usage) in shiftedSymbols {
            strokes[character] = CharacterStroke(usage: usage, needsShift: true)
        }
        return strokes
    }()
}
