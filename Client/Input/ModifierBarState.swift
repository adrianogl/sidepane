import SidePaneKit

struct ModifierBarState {
    var latches: [KeyModifier: ModifierLatch] = [:]
    var typedWord = ""
    var completions: [String] = []

    func latch(of modifier: KeyModifier) -> ModifierLatch {
        latches[modifier] ?? .off
    }

    var showsFunctionLayer: Bool {
        latch(of: .function) != .off
    }
}
