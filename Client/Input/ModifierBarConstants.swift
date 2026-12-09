import CoreGraphics

enum ModifierBarConstants {
    static let leadingKeys: [ModifierBarKey] = [
        .key(.escape), .modifier(.function), .modifier(.control), .modifier(.option), .modifier(.command),
    ]
    static let trailingKeys: [ModifierBarKey] = [
        .key(.leftArrow), .key(.upArrow), .key(.downArrow), .key(.rightArrow),
    ]

    static let labels: [ModifierBarKey: ModifierBarLabel] = [
        .key(.escape): ModifierBarLabel(symbol: "esc", name: nil, accessibilityName: "Esc"),
        .modifier(.function): ModifierBarLabel(symbol: "fn", name: "função", accessibilityName: "Função"),
        .modifier(.control): ModifierBarLabel(symbol: "⌃", name: "control", accessibilityName: "Control"),
        .modifier(.option): ModifierBarLabel(symbol: "⌥", name: "option", accessibilityName: "Option"),
        .modifier(.command): ModifierBarLabel(symbol: "⌘", name: "command", accessibilityName: "Command"),
        .key(.leftArrow): ModifierBarLabel(
            symbol: "←", name: nil, accessibilityName: "Seta para a esquerda", functionSymbol: "↖", functionAccessibilityName: "Home"
        ),
        .key(.upArrow): ModifierBarLabel(
            symbol: "↑", name: nil, accessibilityName: "Seta para cima", functionSymbol: "⇞", functionAccessibilityName: "Page up"
        ),
        .key(.downArrow): ModifierBarLabel(
            symbol: "↓", name: nil, accessibilityName: "Seta para baixo", functionSymbol: "⇟", functionAccessibilityName: "Page down"
        ),
        .key(.rightArrow): ModifierBarLabel(
            symbol: "→", name: nil, accessibilityName: "Seta para a direita", functionSymbol: "↘", functionAccessibilityName: "End"
        ),
    ]

    static let barHeight: CGFloat = 56
    static let accessoryMetrics = ModifierBarMetrics(
        keyHeight: 42, modifierKeyWidth: 88, plainKeyWidth: 52, keySpacing: 8, symbolFontSize: 18, nameFontSize: 11
    )
    static let groupSpacing: CGFloat = 16
    static let horizontalInset: CGFloat = 8
    static let panelCornerRadius: CGFloat = 20
    static let panelOverlapBelow: CGFloat = 20
    static let panelBackground = ThemedHex(light: 0xDDDEE4, dark: 0x363637)
    static let cornerRadius: CGFloat = 8
    static let suggestionFontSize: CGFloat = 17
    static let functionKeyFontSize: CGFloat = 14
    static let functionKeySpacing: CGFloat = 4
    static let functionKeyCornerRadius: CGFloat = 6
    static let centerMinimumWidth: CGFloat = 300
    static let suggestionSlotCount = 3
    static let completionLimit = 2
    static let keyBackground = ThemedHex(light: 0xFFFFFF, dark: 0x565656)
    static let keyForeground = ThemedHex(light: 0x000000, dark: 0xFFFFFF)
    static let secondaryForeground = ThemedHex(light: 0x6B6F76, dark: 0xAEB5BF)
    static let accent = ThemedHex(light: 0x0A84FF, dark: 0x6FB6FF)
    static let accentForeground = ThemedHex(light: 0xFFFFFF, dark: 0x0B1A2E)
    static let centerBackground = ThemedHex(light: 0xCBCDD3, dark: 0x2C2C2E)
    static let highlightedSuggestion = ThemedHex(light: 0xFFFFFF, dark: 0x4A4A4C)
    static let functionKeyBackground = ThemedHex(light: 0xADB3BC, dark: 0x4A4A4C)
    static let onceBorderWidth: CGFloat = 2
}
