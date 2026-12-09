import SidePaneKit
import UIKit

final class MacKeyboardView: UIInputView, UIInputViewAudioFeedback {
    var onAction: ((MacKeyboardAction) -> Void)?
    private var keyButtons: [MacKeyButton] = []
    private var leadingStripButtons: [MacKeyButton] = []
    private var trailingStripButtons: [MacKeyButton] = []
    private let strip = MacKeyboardStrip()

    func pushDictationLevel(_ level: Float) {
        strip.pushDictationLevel(level)
    }
    private let accentPopup = MacAccentPopup()
    private let emojiPanel = MacEmojiPanel()
    private var state = MacKeyboardState()
    private var heightConstraint: NSLayoutConstraint?
    private var repeatTimer: Timer?

    init() {
        let initialHeight = MacKeyboardMetrics(width: UIScreen.main.bounds.width).totalHeight
        super.init(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: initialHeight), inputViewStyle: .default)
        allowsSelfSizing = true
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor(MacKeyboardConstants.keyboardBackground)
        layer.cornerCurve = .continuous
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        isMultipleTouchEnabled = true
        strip.onAction = { [weak self] action in self?.emit(action) }
        addSubview(strip)
        for spec in MacKeyboardLayout.rows.flatMap(\.keys) {
            let button = MacKeyButton(spec: spec)
            button.isExclusiveTouch = false
            wire(button)
            keyButtons.append(button)
            addSubview(button)
        }
        leadingStripButtons = MacKeyboardLayout.stripLeadingKeys.map(makeStripButton)
        trailingStripButtons = MacKeyboardLayout.stripTrailingKeys.map(makeStripButton)
        emojiPanel.isHidden = true
        emojiPanel.onEmoji = { [weak self] emoji in
            UIDevice.current.playInputClick()
            self?.emit(.character(emoji))
        }
        addSubview(emojiPanel)
        accentPopup.isHidden = true
        addSubview(accentPopup)
        let height = heightAnchor.constraint(equalToConstant: initialHeight)
        height.isActive = true
        heightConstraint = height
        render(state)
    }

    required init?(coder: NSCoder) { nil }

    var enableInputClicksWhenVisible: Bool { true }

    func render(_ newState: MacKeyboardState) {
        state = newState
        emojiPanel.isHidden = !newState.showsEmoji
        strip.render(newState)
        for button in keyButtons + leadingStripButtons + trailingStripButtons {
            let presentation = MacKeyPresentation(spec: button.spec, state: newState)
            button.configure(face: presentation.face, style: presentation.style, accessibilityName: presentation.accessibilityName)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let metrics = MacKeyboardMetrics(width: bounds.width)
        if heightConstraint?.constant != metrics.totalHeight {
            heightConstraint?.constant = metrics.totalHeight
        }
        layer.cornerRadius = MacKeyboardConstants.keyboardCornerRadius * metrics.scale
        layoutStrip(metrics)
        var y = metrics.stripHeight
        var index = 0
        for (rowIndex, row) in MacKeyboardLayout.rows.enumerated() {
            let rowHeight = rowIndex == 0 ? metrics.numberRowHeight : metrics.letterRowHeight
            var x = metrics.sidePadding
            var previous = CGRect.zero
            for spec in row.keys {
                let button = keyButtons[index]
                button.scale = metrics.scale
                if spec.isStackedUnderPrevious {
                    let half = (rowHeight - metrics.rowGap / 2) / 2
                    previous.size.height = half
                    keyButtons[index - 1].frame = previous
                    button.frame = CGRect(x: previous.minX, y: y + rowHeight - half, width: previous.width, height: half)
                } else {
                    let width = metrics.unit * CGFloat(spec.width) - metrics.keyGap
                    previous = CGRect(x: x, y: y, width: width, height: rowHeight)
                    button.frame = previous
                    x += width + metrics.keyGap
                }
                index += 1
            }
            y += rowHeight + metrics.rowGap
        }
        applyBottomOuterCorners(metrics)
        let letterRows = keyButtons.filter { MacKeyboardLayout.rows[1...3].flatMap(\.keys).contains($0.spec) }
        let panelTop = letterRows.map(\.frame.minY).min() ?? 0
        let panelBottom = letterRows.map(\.frame.maxY).max() ?? 0
        emojiPanel.scale = metrics.scale
        emojiPanel.frame = CGRect(x: 0, y: panelTop, width: bounds.width, height: panelBottom - panelTop)
        bringSubviewToFront(emojiPanel)
        bringSubviewToFront(accentPopup)
    }

    private func makeStripButton(_ spec: MacKeySpec) -> MacKeyButton {
        let button = MacKeyButton(spec: spec)
        wire(button)
        addSubview(button)
        return button
    }

    private func layoutStrip(_ metrics: MacKeyboardMetrics) {
        let scale = metrics.scale
        let top = MacKeyboardConstants.stripKeyTop * scale
        let height = MacKeyboardConstants.stripKeyHeight * scale
        var x = metrics.sidePadding
        for button in leadingStripButtons {
            let width = (button.spec.kind == .key(.escape) ? MacKeyboardConstants.stripEscapeWidth : MacKeyboardConstants.stripModifierWidth) * scale
            button.scale = scale
            button.frame = CGRect(x: x, y: top, width: width, height: height)
            x += width + metrics.keyGap
        }
        let outerRadius = (MacKeyboardConstants.keyboardCornerRadius - MacKeyboardConstants.stripKeyTop) * scale
        leadingStripButtons.first?.outerCorners = .topLeft
        leadingStripButtons.first?.outerCornerRadius = outerRadius
        trailingStripButtons.last?.outerCorners = .topRight
        trailingStripButtons.last?.outerCornerRadius = outerRadius
        let centerStart = x - metrics.keyGap + MacKeyboardConstants.stripGroupSpacing * scale
        var right = bounds.width - metrics.sidePadding
        for button in trailingStripButtons.reversed() {
            let width = MacKeyboardConstants.stripArrowWidth * scale
            button.scale = scale
            button.frame = CGRect(x: right - width, y: top, width: width, height: height)
            right -= width + metrics.keyGap
        }
        let centerEnd = right + metrics.keyGap - MacKeyboardConstants.stripGroupSpacing * scale
        strip.scale = scale
        strip.frame = CGRect(x: centerStart, y: top, width: max(0, centerEnd - centerStart), height: height)
    }

    private func wire(_ button: MacKeyButton) {
        if case let .key(key) = button.spec.kind, MacKeyboardConstants.repeatingKeys.contains(key) {
            button.addAction(UIAction { [weak self] _ in self?.startRepeating(key) }, for: .touchDown)
            button.addAction(UIAction { [weak self] _ in self?.stopRepeating() }, for: [.touchUpInside, .touchUpOutside, .touchCancel])
            return
        }
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button else { return }
            self.tap(button)
        }, for: .touchUpInside)
        if case let .character(unshifted, _) = button.spec.kind, MacKeyboardConstants.accents[unshifted] != nil {
            let press = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
            press.minimumPressDuration = MacKeyboardConstants.longPressDuration
            button.addGestureRecognizer(press)
        }
    }

    private func tap(_ button: MacKeyButton) {
        UIDevice.current.playInputClick()
        switch button.spec.kind {
        case .character:
            if let character = state.character(for: button.spec) {
                emit(.character(character))
            }
        case let .key(key):
            emit(.key(key))
        case let .modifier(modifier):
            emit(.modifier(modifier))
        case .capsLock:
            emit(.capsLock)
        case .emoji:
            emit(.toggleEmoji)
        case .symbols:
            emit(.toggleSymbols)
        case .dictation:
            emit(.toggleDictation)
        case .dismiss:
            emit(.dismiss)
        }
    }

    private func emit(_ action: MacKeyboardAction) {
        onAction?(action)
    }

    private func startRepeating(_ key: SoftKeyboardKey) {
        UIDevice.current.playInputClick()
        emit(.key(key))
        repeatTimer?.invalidate()
        repeatTimer = Timer.scheduledTimer(withTimeInterval: MacKeyboardConstants.repeatDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.repeatTimer = Timer.scheduledTimer(withTimeInterval: MacKeyboardConstants.repeatInterval, repeats: true) { _ in
                    MainActor.assumeIsolated { self?.emit(.repeatLastKey) }
                }
            }
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    private func applyBottomOuterCorners(_ metrics: MacKeyboardMetrics) {
        let screenRadius = window.map { MacKeyboardView.displayCornerRadius(of: $0.screen) }
            ?? MacKeyboardConstants.keyboardCornerRadius * metrics.scale
        let outerRadius = screenRadius - metrics.bottomPadding
        let corners: (UIRectCorner, UIRectCorner) = outerRadius > 0 ? (.bottomLeft, .bottomRight) : ([], [])
        let bottomKeys = (MacKeyboardLayout.rows.last?.keys ?? [])
        for button in keyButtons {
            if button.spec == bottomKeys.first {
                button.outerCorners = corners.0
            } else if button.spec == bottomKeys.last {
                button.outerCorners = corners.1
            } else {
                continue
            }
            button.outerCornerRadius = outerRadius
        }
    }

    private static func displayCornerRadius(of screen: UIScreen) -> CGFloat {
        (screen.value(forKey: MacKeyboardConstants.displayCornerRadiusKey) as? CGFloat) ?? 0
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            stopRepeating()
        }
    }

    private func stopRepeating() {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    @objc private func longPress(_ gesture: UILongPressGestureRecognizer) {
        guard let button = gesture.view as? MacKeyButton,
              case let .character(unshifted, _) = button.spec.kind,
              let variants = MacKeyboardConstants.accents[unshifted]
        else { return }
        guard let base = state.character(for: button.spec) else { return }
        guard !state.showsSymbols else {
            if gesture.state == .ended {
                UIDevice.current.playInputClick()
                emit(.character(base))
            }
            return
        }
        let shown = [base] + variants.map { base.isUppercase ? Character($0.uppercased()) : $0 }
        let location = gesture.location(in: self)
        switch gesture.state {
        case .began:
            accentPopup.show(shown, above: button.frame, in: bounds)
        case .changed:
            accentPopup.select(at: location, in: self)
        case .ended:
            if let character = accentPopup.selectedCharacter {
                UIDevice.current.playInputClick()
                emit(.character(character))
            }
            accentPopup.isHidden = true
        default:
            accentPopup.isHidden = true
        }
    }
}
