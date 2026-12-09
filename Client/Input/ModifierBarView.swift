import SidePaneKit
import UIKit

final class ModifierBarView: UIInputView {
    var onAction: ((ModifierBarAction) -> Void)?
    private var buttons: [ModifierBarKey: UIButton] = [:]
    private var suggestionButtons: [UIButton] = []
    private var suggestionWords: [String?] = []
    private let suggestionStack = UIStackView()
    private let functionStack = UIStackView()
    private let centerArea = UIView()
    private var showsFunctionLayer = false

    private let metrics: ModifierBarMetrics
    private lazy var leadingStack = makeStack(ModifierBarConstants.leadingKeys)
    private lazy var trailingStack = makeStack(ModifierBarConstants.trailingKeys)

    init() {
        metrics = ModifierBarConstants.accessoryMetrics
        super.init(frame: CGRect(x: 0, y: 0, width: 0, height: ModifierBarConstants.barHeight), inputViewStyle: .default)
        allowsSelfSizing = true
        backgroundColor = .clear
        clipsToBounds = false
        buildCenter()
        buildAccessoryRow()
        render(ModifierBarState())
    }

    private func buildAccessoryRow() {
        let panel = UIView()
        panel.backgroundColor = UIColor(ModifierBarConstants.panelBackground)
        panel.layer.cornerRadius = ModifierBarConstants.panelCornerRadius
        panel.layer.cornerCurve = .continuous
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        let content = UIView()
        content.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(content)
        panel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(panel)
        let row = UIStackView(arrangedSubviews: [leadingStack, centerArea, trailingStack])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = ModifierBarConstants.groupSpacing
        row.translatesAutoresizingMaskIntoConstraints = false
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.alwaysBounceHorizontal = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(row)
        content.addSubview(scroll)
        let inset = ModifierBarConstants.horizontalInset
        let fillsWidth = row.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -2 * inset)
        fillsWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: ModifierBarConstants.barHeight),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: ModifierBarConstants.panelOverlapBelow),
            content.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor),
            content.topAnchor.constraint(equalTo: topAnchor),
            content.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: content.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: inset),
            row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -inset),
            row.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            row.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            row.widthAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.widthAnchor, constant: -2 * inset),
            fillsWidth,
            centerArea.widthAnchor.constraint(greaterThanOrEqualToConstant: ModifierBarConstants.centerMinimumWidth),
        ])
    }

    required init?(coder: NSCoder) { nil }

    func render(_ state: ModifierBarState) {
        showsFunctionLayer = state.showsFunctionLayer
        for (key, button) in buttons {
            switch key {
            case let .modifier(modifier):
                style(button, latch: state.latch(of: modifier))
            case .key:
                relabel(button, key: key)
            }
        }
        functionStack.isHidden = !showsFunctionLayer
        suggestionStack.isHidden = showsFunctionLayer
        centerArea.backgroundColor = showsFunctionLayer ? .clear : UIColor(ModifierBarConstants.centerBackground)
        renderSuggestions(typedWord: state.typedWord, completions: state.completions)
    }

    private func buildCenter() {
        centerArea.translatesAutoresizingMaskIntoConstraints = false
        centerArea.heightAnchor.constraint(equalToConstant: metrics.keyHeight).isActive = true
        centerArea.layer.cornerRadius = ModifierBarConstants.cornerRadius
        centerArea.clipsToBounds = true
        centerArea.setContentHuggingPriority(.defaultLow, for: .horizontal)
        suggestionStack.axis = .horizontal
        suggestionStack.distribution = .fillEqually
        functionStack.axis = .horizontal
        functionStack.distribution = .fillEqually
        functionStack.spacing = ModifierBarConstants.functionKeySpacing
        for _ in 0..<ModifierBarConstants.suggestionSlotCount {
            let index = suggestionButtons.count
            let button = UIButton(configuration: .plain(), primaryAction: UIAction { [weak self] _ in self?.tapSuggestion(at: index) })
            suggestionButtons.append(button)
            suggestionStack.addArrangedSubview(button)
        }
        for number in 1...SoftKeyboard.functionKeyCount {
            functionStack.addArrangedSubview(makeFunctionKey(number))
        }
        for stack in [suggestionStack, functionStack] {
            stack.translatesAutoresizingMaskIntoConstraints = false
            centerArea.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: centerArea.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: centerArea.trailingAnchor),
                stack.topAnchor.constraint(equalTo: centerArea.topAnchor),
                stack.bottomAnchor.constraint(equalTo: centerArea.bottomAnchor),
            ])
        }
    }

    private func makeFunctionKey(_ number: Int) -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .fixed
        configuration.background.cornerRadius = ModifierBarConstants.functionKeyCornerRadius
        configuration.background.backgroundColor = UIColor(ModifierBarConstants.functionKeyBackground)
        configuration.baseForegroundColor = UIColor(ModifierBarConstants.keyForeground)
        configuration.contentInsets = .zero
        configuration.attributedTitle = AttributedString(
            "F\(number)",
            attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: ModifierBarConstants.functionKeyFontSize)])
        )
        return UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.onAction?(.functionKey(number)) })
    }

    private func renderSuggestions(typedWord: String, completions: [String]) {
        let words: [String?] = typedWord.isEmpty ? [] : [typedWord] + completions.prefix(ModifierBarConstants.completionLimit).map { $0 }
        suggestionWords = words
        for (index, button) in suggestionButtons.enumerated() {
            let word = words.indices.contains(index) ? words[index] : nil
            var configuration = UIButton.Configuration.plain()
            configuration.background.cornerRadius = 0
            configuration.background.backgroundColor = index == 1 && word != nil ? UIColor(ModifierBarConstants.highlightedSuggestion) : .clear
            configuration.baseForegroundColor = UIColor(index == 0 ? ModifierBarConstants.secondaryForeground : ModifierBarConstants.keyForeground)
            configuration.titleLineBreakMode = .byTruncatingTail
            let title = word.map { index == 0 ? "“\($0)”" : $0 } ?? ""
            configuration.attributedTitle = AttributedString(
                title,
                attributes: AttributeContainer([.font: UIFont.systemFont(
                    ofSize: ModifierBarConstants.suggestionFontSize,
                    weight: index == 1 ? .semibold : .regular
                )])
            )
            button.configuration = configuration
            button.isEnabled = word != nil
        }
    }

    private func tapSuggestion(at index: Int) {
        guard suggestionWords.indices.contains(index), let word = suggestionWords[index] else { return }
        onAction?(.suggestion(word))
    }

    private func makeStack(_ keys: [ModifierBarKey]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: keys.map(makeButton))
        stack.axis = .horizontal
        stack.spacing = metrics.keySpacing
        return stack
    }

    private func makeButton(_ key: ModifierBarKey) -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .fixed
        configuration.background.cornerRadius = ModifierBarConstants.cornerRadius
        configuration.titleAlignment = .center
        configuration.contentInsets = .zero
        let action: ModifierBarAction
        switch key {
        case let .modifier(modifier): action = .modifier(modifier)
        case let .key(softKey): action = .key(softKey)
        }
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.onAction?(action) })
        let isModifier = if case .modifier = key { true } else { false }
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: isModifier ? metrics.modifierKeyWidth : metrics.plainKeyWidth),
            button.heightAnchor.constraint(equalToConstant: metrics.keyHeight),
        ])
        buttons[key] = button
        relabel(button, key: key)
        style(button, latch: .off)
        return button
    }

    private func relabel(_ button: UIButton, key: ModifierBarKey) {
        guard var configuration = button.configuration, let label = ModifierBarConstants.labels[key] else { return }
        let symbol = showsFunctionLayer ? label.functionSymbol ?? label.symbol : label.symbol
        configuration.attributedTitle = AttributedString(
            symbol,
            attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: metrics.symbolFontSize, weight: .medium)])
        )
        if let name = label.name {
            configuration.attributedSubtitle = AttributedString(
                name,
                attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: metrics.nameFontSize)])
            )
        }
        if case .key = key {
            configuration.background.backgroundColor = UIColor(ModifierBarConstants.keyBackground)
            configuration.baseForegroundColor = UIColor(ModifierBarConstants.keyForeground)
        }
        button.configuration = configuration
        button.accessibilityLabel = showsFunctionLayer ? label.functionAccessibilityName ?? label.accessibilityName : label.accessibilityName
    }

    private func style(_ button: UIButton, latch: ModifierLatch) {
        guard var configuration = button.configuration else { return }
        let accent = UIColor(ModifierBarConstants.accent)
        configuration.background.backgroundColor = latch == .locked ? accent : UIColor(ModifierBarConstants.keyBackground)
        configuration.baseForegroundColor = latch == .locked ? UIColor(ModifierBarConstants.accentForeground) : UIColor(ModifierBarConstants.keyForeground)
        configuration.background.strokeColor = latch == .once ? accent : .clear
        configuration.background.strokeWidth = latch == .once ? ModifierBarConstants.onceBorderWidth : 0
        button.configuration = configuration
        button.accessibilityValue = switch latch {
        case .off: nil
        case .once: "Ativa para a próxima tecla"
        case .locked: "Travada"
        }
    }
}
