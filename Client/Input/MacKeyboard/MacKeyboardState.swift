import SidePaneKit

struct MacKeyboardState {
    var latches: [KeyModifier: ModifierLatch] = [:]
    var capsLock = false
    var showsSymbols = false
    var showsEmoji = false
    var isDictating = false
    var typedWord = ""
    var completions: [String] = []

    func latch(of modifier: KeyModifier) -> ModifierLatch {
        latches[modifier] ?? .off
    }

    var showsFunctionLayer: Bool {
        latch(of: .function) != .off
    }

    var isShifted: Bool {
        latch(of: .shift) != .off
    }

    var hasShortcutLatch: Bool {
        latches.contains { $0.key != .shift && $0.value != .off }
    }

    func character(for spec: MacKeySpec) -> Character? {
        guard case let .character(unshifted, shifted) = spec.kind else { return nil }
        if showsSymbols, let symbol = MacKeyboardLayout.symbolCharacters[spec.id] {
            return symbol
        }
        if unshifted.isLetter {
            return isShifted || (capsLock && !hasShortcutLatch) ? shifted : unshifted
        }
        return isShifted ? shifted : unshifted
    }
}
