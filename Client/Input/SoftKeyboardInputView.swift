import SidePaneKit
import UIKit

final class SoftKeyboardInputView: UIView, UIKeyInput {
    var onOutputs: (([SoftKeyboardOutput]) -> Void)?
    var onClose: (() -> Void)?
    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var smartQuotesType: UITextSmartQuotesType = .no
    var smartDashesType: UITextSmartDashesType = .no
    var smartInsertDeleteType: UITextSmartInsertDeleteType = .no
    var inlinePredictionType: UITextInlinePredictionType = .no
    var keyboardType: UIKeyboardType = .default
    var keyboardAppearance: UIKeyboardAppearance = .dark
    var returnKeyType: UIReturnKeyType = .default
    private let keyboard = SoftKeyboard()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []
    }

    required init?(coder: NSCoder) { nil }

    override var canBecomeFirstResponder: Bool { true }

    var hasText: Bool { true }

    func insertText(_ text: String) {
        send(keyboard.type(text))
    }

    func deleteBackward() {
        send(keyboard.press(.backspace))
    }

    override func resignFirstResponder() -> Bool {
        let wasFirstResponder = isFirstResponder
        let resigned = super.resignFirstResponder()
        guard resigned, wasFirstResponder else { return resigned }
        onClose?()
        return resigned
    }

    private func send(_ outputs: [SoftKeyboardOutput]) {
        guard !outputs.isEmpty else { return }
        onOutputs?(outputs)
    }
}
