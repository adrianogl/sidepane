import SidePaneKit
import UIKit

final class MacKeyboardStrip: UIView {
    var onAction: ((MacKeyboardAction) -> Void)?
    var scale: CGFloat = 1 {
        didSet {
            guard scale != oldValue else { return }
            relabelFunctionKeys()
            render(lastState)
        }
    }
    private let suggestionStack = UIStackView()
    private let functionStack = UIStackView()
    private var suggestionButtons: [UIButton] = []
    private var dividers: [UIView] = []
    private var suggestionWords: [String?] = []
    private var lastState = MacKeyboardState()
    private let waveform = MacWaveformView()
    private let dictatingLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        suggestionStack.axis = .horizontal
        suggestionStack.alignment = .center
        functionStack.axis = .horizontal
        functionStack.distribution = .fillEqually
        for index in 0..<MacKeyboardConstants.suggestionSlotCount {
            if index > 0 {
                let divider = UIView()
                divider.backgroundColor = UIColor(MacKeyboardConstants.divider)
                divider.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    divider.widthAnchor.constraint(equalToConstant: 1),
                    divider.heightAnchor.constraint(equalToConstant: MacKeyboardConstants.stripDividerHeight),
                ])
                dividers.append(divider)
                suggestionStack.addArrangedSubview(divider)
            }
            let button = UIButton(configuration: .plain(), primaryAction: UIAction { [weak self] _ in self?.tapSuggestion(at: index) })
            suggestionButtons.append(button)
            suggestionStack.addArrangedSubview(button)
            if let first = suggestionButtons.first, button !== first {
                button.widthAnchor.constraint(equalTo: first.widthAnchor).isActive = true
            }
        }
        for number in 1...SoftKeyboard.functionKeyCount {
            functionStack.addArrangedSubview(makeFunctionKey(number))
        }
        relabelFunctionKeys()
        addSubview(suggestionStack)
        addSubview(functionStack)
        dictatingLabel.text = MacKeyboardConstants.dictatingTitle
        dictatingLabel.textColor = UIColor(MacKeyboardConstants.keyForeground).withAlphaComponent(0.6)
        waveform.isHidden = true
        dictatingLabel.isHidden = true
        addSubview(waveform)
        addSubview(dictatingLabel)
    }

    func pushDictationLevel(_ level: Float) {
        waveform.push(level)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        suggestionStack.frame = bounds
        functionStack.frame = bounds
        waveform.scale = scale
        dictatingLabel.font = .systemFont(ofSize: MacKeyboardConstants.stripFontSize * 0.8 * scale)
        dictatingLabel.sizeToFit()
        let labelGap = MacKeyboardConstants.waveformBarGap * 4 * scale
        let waveWidth = CGFloat(MacKeyboardConstants.waveformBarCount) * (MacKeyboardConstants.waveformBarWidth + MacKeyboardConstants.waveformBarGap) * scale
        let groupWidth = waveWidth + labelGap + dictatingLabel.bounds.width
        let startX = max(0, (bounds.width - groupWidth) / 2)
        waveform.frame = CGRect(x: startX, y: 0, width: waveWidth, height: bounds.height)
        dictatingLabel.center = CGPoint(x: waveform.frame.maxX + labelGap + dictatingLabel.bounds.width / 2, y: bounds.midY)
    }

    func render(_ state: MacKeyboardState) {
        let startsDictating = state.isDictating && !lastState.isDictating
        lastState = state
        waveform.isHidden = !state.isDictating
        dictatingLabel.isHidden = !state.isDictating
        if startsDictating {
            waveform.reset()
        }
        functionStack.isHidden = !state.showsFunctionLayer || state.isDictating
        suggestionStack.isHidden = state.showsFunctionLayer || state.isDictating
        let words: [String?] = state.typedWord.isEmpty ? [] : [state.typedWord] + state.completions.prefix(MacKeyboardConstants.completionLimit).map { $0 }
        suggestionWords = words
        for (index, button) in suggestionButtons.enumerated() {
            let word = words.indices.contains(index) ? words[index] : nil
            var configuration = UIButton.Configuration.plain()
            configuration.baseForegroundColor = UIColor(MacKeyboardConstants.keyForeground)
            configuration.titleLineBreakMode = .byTruncatingTail
            configuration.contentInsets = .zero
            configuration.attributedTitle = AttributedString(
                word.map { index == 0 ? "“\($0)”" : $0 } ?? "",
                attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: MacKeyboardConstants.stripFontSize * scale)])
            )
            button.configuration = configuration
            button.isEnabled = word != nil
        }
        for divider in dividers {
            divider.isHidden = words.isEmpty
        }
    }

    private func makeFunctionKey(_ number: Int) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.baseForegroundColor = UIColor(MacKeyboardConstants.keyForeground)
        configuration.contentInsets = .zero
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.onAction?(.functionKey(number)) })
        return button
    }

    private func relabelFunctionKeys() {
        for case let (offset, button as UIButton) in functionStack.arrangedSubviews.enumerated() {
            button.configuration?.attributedTitle = AttributedString(
                "F\(offset + 1)",
                attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: MacKeyboardConstants.stripFontSize * scale)])
            )
        }
    }

    private func tapSuggestion(at index: Int) {
        guard suggestionWords.indices.contains(index), let word = suggestionWords[index] else { return }
        onAction?(.suggestion(word))
    }
}
