public enum MacKeyboardLayout {
    public static let rows: [MacKeyboardRow] = [numberRow, topLetterRow, homeRow, bottomLetterRow, bottomRow]
    public static let unitsPerRow = 14.545
    public static let latchableModifiers: [KeyModifier] = [.function, .control, .option, .shift, .command]

    private static func character(_ unshifted: Character, _ shifted: Character) -> MacKeySpec {
        MacKeySpec(id: String(unshifted), kind: .character(unshifted: unshifted, shifted: shifted))
    }

    private static func letters(_ text: String) -> [MacKeySpec] {
        text.map { character($0, Character($0.uppercased())) }
    }

    private static func key(_ id: String, _ key: SoftKeyboardKey, width: Double = 1) -> MacKeySpec {
        MacKeySpec(id: id, kind: .key(key), width: width)
    }

    private static func modifier(_ id: String, _ modifier: KeyModifier, width: Double = 1) -> MacKeySpec {
        MacKeySpec(id: id, kind: .modifier(modifier), width: width)
    }

    private static let numberRow = MacKeyboardRow(keys: [
        character("`", "~"), character("1", "!"), character("2", "@"), character("3", "#"), character("4", "$"),
        character("5", "%"), character("6", "^"), character("7", "&"), character("8", "*"), character("9", "("),
        character("0", ")"), character("-", "_"), character("=", "+"), key("delete", .backspace, width: 1.545),
    ])

    private static let topLetterRow = MacKeyboardRow(
        keys: [key("tab", .tab, width: 1.545)] + letters("qwertyuiop") + [character("[", "{"), character("]", "}"), character("\\", "|")]
    )

    private static let homeRow = MacKeyboardRow(
        keys: [MacKeySpec(id: "caps", kind: .capsLock, width: 1.7725)] + letters("asdfghjkl")
            + [character(";", ":"), character("'", "\""), key("return", .enter, width: 1.7725)]
    )

    private static let bottomLetterRow = MacKeyboardRow(
        keys: [modifier("shiftLeft", .shift, width: 2.2725)] + letters("zxcvbnm")
            + [character(",", "<"), character(".", ">"), character("/", "?"), modifier("shiftRight", .shift, width: 2.2725)]
    )

    private static let bottomRow = MacKeyboardRow(keys: [
        MacKeySpec(id: "emoji", kind: .emoji, width: 1.425),
        MacKeySpec(id: "symbolsLeft", kind: .symbols, width: 1.425),
        MacKeySpec(id: "dictation", kind: .dictation, width: 1.425),
        MacKeySpec(id: "space", kind: .character(unshifted: " ", shifted: " "), width: 5.966),
        MacKeySpec(id: "symbolsRight", kind: .symbols, width: 2.1515),
        MacKeySpec(id: "dismiss", kind: .dismiss, width: 2.1515),
    ])

    public static let symbolCharacters: [String: Character] = Dictionary(uniqueKeysWithValues: zip(
        "qwertyuiopasdfghjklzxcvbnm".map(String.init),
        "[]{}#%^*+=-/:;()$&@€£¥•…¿¡"
    ))

    public static let stripLeadingKeys: [MacKeySpec] = [
        MacKeySpec(id: "esc", kind: .key(.escape)),
        MacKeySpec(id: "fn", kind: .modifier(.function)),
        MacKeySpec(id: "control", kind: .modifier(.control)),
        MacKeySpec(id: "option", kind: .modifier(.option)),
        MacKeySpec(id: "command", kind: .modifier(.command)),
    ]

    public static let stripTrailingKeys: [MacKeySpec] = [
        MacKeySpec(id: "left", kind: .key(.leftArrow)),
        MacKeySpec(id: "up", kind: .key(.upArrow)),
        MacKeySpec(id: "down", kind: .key(.downArrow)),
        MacKeySpec(id: "right", kind: .key(.rightArrow)),
    ]
}
