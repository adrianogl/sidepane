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
    var keyboardAppearance: UIKeyboardAppearance = .default
    var returnKeyType: UIReturnKeyType = .default
    private let usesMacKeyboard = UIDevice.current.userInterfaceIdiom == .pad
    private lazy var keyboard = SoftKeyboard(
        latchableModifiers: usesMacKeyboard ? MacKeyboardLayout.latchableModifiers : SoftKeyboard.latchableModifiers
    )
    private var capsLock = false
    private var showsSymbols = false
    private var showsEmoji = false
    private let dictation = MacDictation()
    private var dictatedText = ""
    private var acceptsDictation = false
    private var lastKeyOutputs: [SoftKeyboardOutput] = []
    private lazy var modifierBar = ModifierBarView()
    private lazy var macKeyboard = MacKeyboardView()
    private let suggester = WordSuggester()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []
        if usesMacKeyboard {
            macKeyboard.onAction = { [weak self] action in self?.perform(action) }
            dictation.onTranscript = { [weak self] text in self?.applyDictation(text) }
            dictation.onStop = { [weak self] in self?.renderBar() }
            dictation.onLevel = { [weak self] level in self?.macKeyboard.pushDictationLevel(level) }
        } else {
            modifierBar.onAction = { [weak self] action in self?.perform(action) }
        }
    }

    required init?(coder: NSCoder) { nil }

    override var canBecomeFirstResponder: Bool { true }

    override var inputView: UIView? { usesMacKeyboard ? macKeyboard : nil }

    override var inputAccessoryView: UIView? { usesMacKeyboard ? nil : modifierBar }

    var hasText: Bool { true }

    func insertText(_ text: String) {
        stopDictation()
        send(keyboard.type(text))
    }

    func deleteBackward() {
        stopDictation()
        send(keyboard.press(.backspace))
    }

    override func resignFirstResponder() -> Bool {
        let wasFirstResponder = isFirstResponder
        let resigned = super.resignFirstResponder()
        guard resigned, wasFirstResponder else { return resigned }
        stopDictation()
        showsEmoji = false
        send(keyboard.clearModifiers())
        keyboard.resetWord()
        renderBar()
        onClose?()
        return resigned
    }

    func applyHostAppearance(isDark: Bool) {
        let style: UIUserInterfaceStyle = isDark ? .dark : .light
        keyboardAppearance = isDark ? .dark : .light
        macKeyboard.overrideUserInterfaceStyle = style
        modifierBar.overrideUserInterfaceStyle = style
        if isFirstResponder {
            reloadInputViews()
        }
    }

    func forgetModifiers() {
        _ = keyboard.clearModifiers()
        keyboard.resetWord()
        renderBar()
    }

    func resetWord() {
        guard !keyboard.currentWord.isEmpty else { return }
        keyboard.resetWord()
        renderBar()
    }

    private func perform(_ action: ModifierBarAction) {
        switch action {
        case let .modifier(modifier):
            send(keyboard.toggle(modifier))
        case let .key(key):
            send(keyboard.press(key))
        case let .functionKey(number):
            send(keyboard.pressFunctionKey(number))
        case let .suggestion(word):
            send(keyboard.accept(word))
        }
    }

    private func perform(_ action: MacKeyboardAction) {
        if action.sendsInput {
            stopDictation()
        }
        switch action {
        case let .character(character):
            send(keyboard.type(String(character)))
        case let .key(key):
            lastKeyOutputs = keyboard.press(key)
            send(lastKeyOutputs)
        case .repeatLastKey:
            keyboard.resetWord()
            send(lastKeyOutputs)
        case let .functionKey(number):
            send(keyboard.pressFunctionKey(number))
        case let .modifier(modifier):
            send(keyboard.toggle(modifier))
        case .toggleSymbols:
            showsSymbols.toggle()
            showsEmoji = false
            renderBar()
        case .toggleEmoji:
            showsEmoji.toggle()
            renderBar()
        case .toggleDictation:
            if dictation.isRunning {
                stopDictation()
            } else {
                startDictation()
            }
            renderBar()
        case .capsLock:
            capsLock.toggle()
            renderBar()
        case let .suggestion(word):
            send(keyboard.accept(word))
        case .dismiss:
            _ = resignFirstResponder()
        }
    }

    private func startDictation() {
        send(keyboard.clearModifiers())
        keyboard.resetWord()
        dictatedText = ""
        acceptsDictation = true
        dictation.start(languageCode: textInputMode?.primaryLanguage)
    }

    private func stopDictation() {
        acceptsDictation = false
        dictation.stop()
    }

    private func applyDictation(_ transcript: String) {
        guard acceptsDictation else { return }
        if TranscriptEdit.startsNewSegment(from: dictatedText, to: transcript) {
            send(keyboard.type(" " + transcript))
            dictatedText = transcript
            return
        }
        let edit = TranscriptEdit(from: dictatedText, to: transcript)
        guard !edit.isEmpty else { return }
        for _ in 0..<edit.deleteCount {
            send(keyboard.press(.backspace))
        }
        if !edit.insertion.isEmpty {
            send(keyboard.type(edit.insertion))
        }
        dictatedText = transcript
    }

    private func send(_ outputs: [SoftKeyboardOutput]) {
        renderBar()
        guard !outputs.isEmpty else { return }
        onOutputs?(outputs)
    }

    private func renderBar() {
        let typedWord = keyboard.hasShortcutModifier ? "" : keyboard.currentWord
        let completions = suggester.completions(
            for: typedWord,
            languageCode: textInputMode?.primaryLanguage,
            limit: ModifierBarConstants.completionLimit
        )
        if usesMacKeyboard {
            macKeyboard.render(MacKeyboardState(
                latches: keyboard.latches,
                capsLock: capsLock,
                showsSymbols: showsSymbols,
                showsEmoji: showsEmoji,
                isDictating: dictation.isRunning,
                typedWord: typedWord,
                completions: completions
            ))
        } else {
            modifierBar.render(ModifierBarState(latches: keyboard.latches, typedWord: typedWord, completions: completions))
        }
    }
}
