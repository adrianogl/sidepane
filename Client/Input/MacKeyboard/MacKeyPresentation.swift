import SidePaneKit

struct MacKeyPresentation {
    let face: MacKeyFace
    let style: MacKeyStyle
    let accessibilityName: String

    init(spec: MacKeySpec, state: MacKeyboardState) {
        switch spec.kind {
        case let .character(unshifted, shifted):
            if unshifted == " " {
                face = .blank
                accessibilityName = "espaço"
            } else if unshifted.isLetter {
                let shown = state.character(for: spec) ?? unshifted
                face = .letter(String(shown))
                accessibilityName = String(shown)
            } else {
                face = .symbol(top: String(shifted), bottom: String(unshifted))
                accessibilityName = String(state.isShifted ? shifted : unshifted)
            }
            style = .normal
        case .key(.escape):
            face = .text(MacKeyboardConstants.escapeTitle)
            accessibilityName = "esc"
            style = .normal
        case let .key(key):
            let functionFace = state.showsFunctionLayer ? MacKeyboardConstants.functionFaceByKey[key] : nil
            face = functionFace ?? MacKeyboardConstants.faceByKey[key] ?? .blank
            accessibilityName = MacKeyboardConstants.accessibilityNameByKey[key] ?? ""
            style = .normal
        case .modifier(.shift):
            let latch = state.latch(of: .shift)
            face = .icon(latch == .off ? MacKeyboardConstants.shiftIcon : MacKeyboardConstants.shiftActiveIcon, corner: spec.id == "shiftLeft" ? .leading : .trailing)
            accessibilityName = "shift"
            style = .normal
        case let .modifier(modifier):
            let labels = MacKeyboardConstants.modifierSymbols[modifier]
            face = .compactModifier(symbol: labels?.symbol ?? "", name: labels?.name ?? "")
            accessibilityName = labels?.name ?? ""
            style = Self.style(for: state.latch(of: modifier))
        case .emoji:
            face = state.showsEmoji ? .caption(MacKeyboardConstants.lettersTitle, corner: .leading) : .emojiGlyph
            accessibilityName = state.showsEmoji ? "letras" : "emoji"
            style = .normal
        case .symbols:
            face = .caption(state.showsSymbols ? MacKeyboardConstants.lettersTitle : MacKeyboardConstants.symbolsTitle, corner: spec.id == "symbolsLeft" ? .leading : .trailing)
            accessibilityName = state.showsSymbols ? "letras" : "símbolos"
            style = .normal
        case .dictation:
            face = .icon(state.isDictating ? MacKeyboardConstants.dictationActiveIcon : MacKeyboardConstants.dictationIcon, corner: .leading)
            accessibilityName = "ditado"
            style = state.isDictating ? .locked : .normal
        case .dismiss:
            face = .icon(MacKeyboardConstants.dismissIcon, corner: .trailing)
            accessibilityName = "Fechar teclado"
            style = .normal
        case .capsLock:
            face = .icon(state.capsLock ? MacKeyboardConstants.capsLockActiveIcon : MacKeyboardConstants.capsLockIcon, corner: .leading)
            accessibilityName = "caps lock"
            style = .normal
        }
    }

    private static func style(for latch: ModifierLatch) -> MacKeyStyle {
        switch latch {
        case .off: .normal
        case .once: .once
        case .locked: .locked
        }
    }
}
