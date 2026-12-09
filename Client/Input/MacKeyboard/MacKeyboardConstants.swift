import AVFoundation
import SidePaneKit
import UIKit

enum MacKeyboardConstants {
    static let unitsPerRow = CGFloat(MacKeyboardLayout.unitsPerRow)
    static let letterRowCount = MacKeyboardLayout.rows.count - 1
    static let referenceWidth: CGFloat = 1366
    static let sidePadding: CGFloat = 4.2
    static let keyGap: CGFloat = 8.9
    static let rowGap: CGFloat = 8
    static let numberRowHeight: CGFloat = 60
    static let letterRowHeight: CGFloat = 80
    static let stripHeight: CGFloat = 61.8
    static let stripKeyTop: CGFloat = 4.2
    static let stripKeyHeight: CGFloat = 49.6
    static let stripEscapeWidth: CGFloat = 70
    static let stripModifierWidth: CGFloat = 92
    static let stripArrowWidth: CGFloat = 62
    static let stripGroupSpacing: CGFloat = 16
    static let compactSymbolFontSize: CGFloat = 17
    static let compactNameFontSize: CGFloat = 11
    static let bottomPadding: CGFloat = 4.2
    static let displayCornerRadiusKey = "_displayCornerRadius"
    static let cornerRadius: CGFloat = 10
    static let keyboardCornerRadius: CGFloat = 26
    static let letterFontRatio: CGFloat = 0.2625
    static let symbolFontRatio: CGFloat = 0.27
    static let symbolTopBaselineRatio: CGFloat = 0.435
    static let symbolBottomBaselineRatio: CGFloat = 0.777
    static let edgeInset: CGFloat = 14.9
    static let leadingIconInset: CGFloat = 12
    static let iconBottomInset: CGFloat = 10
    static let iconPointSize: CGFloat = 20
    static let arrowPointSize: CGFloat = 11
    static let captionFontSize: CGFloat = 16.5
    static let captionBottomInset: CGFloat = 13.2
    static let modifierSymbolBaselineRatio: CGFloat = 0.36
    static let textKeyFontSize: CGFloat = 15
    static let stripFontSize: CGFloat = 17
    static let stripDividerHeight: CGFloat = 24
    static let suggestionSlotCount = 3
    static let completionLimit = 2
    static let onceBorderWidth: CGFloat = 2
    static let repeatDelay: TimeInterval = 0.45
    static let repeatInterval: TimeInterval = 0.07
    static let accentPopupKeyWidth: CGFloat = 56
    static let accentPopupHeight: CGFloat = 60
    static let accentFontSize: CGFloat = 24
    static let longPressDuration: TimeInterval = 0.35

    static let keyBackground = ThemedHex(light: 0xFFFFFF, dark: 0x454545)
    static let pressedBackground = ThemedHex(light: 0xB4B8C0, dark: 0x6B6B6B)
    static let keyboardBackground = ThemedHex(light: 0xE0E2E7, dark: 0x212121)
    static let keyForeground = ThemedHex(light: 0x000000, dark: 0xFFFFFF)
    static let secondaryForeground = ThemedHex(light: 0x6B6F76, dark: 0xAEB5BF)
    static let divider = ThemedHex(light: 0xB4B8C0, dark: 0x4A4A4A)
    static let accent = ThemedHex(light: 0x0A84FF, dark: 0x6FB6FF)
    static let accentForeground = ThemedHex(light: 0xFFFFFF, dark: 0x0B1A2E)

    static let repeatingKeys: Set<SoftKeyboardKey> = [.backspace, .leftArrow, .rightArrow, .upArrow, .downArrow]

    static let accents: [Character: [Character]] = [
        "a": ["á", "à", "â", "ã", "ä"],
        "e": ["é", "ê", "è", "ë"],
        "i": ["í", "î", "ì", "ï"],
        "o": ["ó", "ô", "õ", "ò", "ö"],
        "u": ["ú", "ü", "ù", "û"],
        "c": ["ç"],
        "n": ["ñ"],
    ]

    static let faceByKey: [SoftKeyboardKey: MacKeyFace] = [
        .backspace: .icon("delete.left", corner: .trailing),
        .tab: .icon("arrow.right.to.line", corner: .leading),
        .enter: .icon("return.left", corner: .trailing),
        .leftArrow: .arrow("arrowtriangle.left.fill"),
        .rightArrow: .arrow("arrowtriangle.right.fill"),
        .upArrow: .arrow("arrowtriangle.up.fill"),
        .downArrow: .arrow("arrowtriangle.down.fill"),
    ]

    static let functionFaceByKey: [SoftKeyboardKey: MacKeyFace] = [
        .backspace: .icon("delete.right", corner: .trailing),
        .leftArrow: .text("home"),
        .rightArrow: .text("end"),
        .upArrow: .text("pg up"),
        .downArrow: .text("pg dn"),
    ]

    static let accessibilityNameByKey: [SoftKeyboardKey: String] = [
        .backspace: "apagar", .tab: "tab", .enter: "return", .escape: "esc",
        .leftArrow: "seta para a esquerda", .rightArrow: "seta para a direita",
        .upArrow: "seta para cima", .downArrow: "seta para baixo",
    ]

    static let modifierSymbols: [KeyModifier: (symbol: String, name: String)] = [
        .control: ("⌃", "control"),
        .option: ("⌥", "option"),
        .command: ("⌘", "command"),
        .function: ("fn", "função"),
    ]

    static let shiftIcon = "shift"
    static let shiftActiveIcon = "shift.fill"
    static let capsLockIcon = "capslock"
    static let capsLockActiveIcon = "capslock.fill"
    static let dismissIcon = "keyboard.chevron.compact.down"
    static let escapeTitle = "esc"
    static let symbolsTitle = ".?123"
    static let lettersTitle = "ABC"
    static let dictationIcon = "mic"
    static let dictationActiveIcon = "mic.fill"
    static let emojiFontSize: CGFloat = 34
    static let emojiGlyphDiameter: CGFloat = 20
    static let emojiGlyphStrokeRatio: CGFloat = 0.075
    static let emojiGlyphBottomInset: CGFloat = 11
    static let dictationBufferSize: AVAudioFrameCount = 1024
    static let waveformBarCount = 32
    static let waveformBarWidth: CGFloat = 3.5
    static let waveformBarGap: CGFloat = 3.5
    static let waveformMaxHeight: CGFloat = 30
    static let waveformRestingLevel: CGFloat = 0.1
    static let waveformAnimationDuration: CFTimeInterval = 0.08
    static let dictatingTitle = "Ditando"
    static let emojiCellSize: CGFloat = 56
    static let emojiRanges: [ClosedRange<UInt32>] = [
        0x1F600...0x1F64F, 0x1F90C...0x1F9FF, 0x1F300...0x1F5FF, 0x1F680...0x1F6FF, 0x2600...0x27BF,
    ]
}
