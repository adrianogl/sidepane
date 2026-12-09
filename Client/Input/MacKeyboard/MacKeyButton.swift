import SidePaneKit
import UIKit

final class MacKeyButton: UIControl {
    let spec: MacKeySpec
    var scale: CGFloat = 1 {
        didSet { if scale != oldValue { setNeedsLayout() } }
    }
    var outerCorners: UIRectCorner = [] {
        didSet { if outerCorners != oldValue { setNeedsLayout() } }
    }
    var outerCornerRadius: CGFloat = 0 {
        didSet { if outerCornerRadius != oldValue { setNeedsLayout() } }
    }
    private let background = UIView()
    private let centerLabel = UILabel()
    private let topLabel = UILabel()
    private let bottomLabel = UILabel()
    private let iconView = UIImageView()
    private var face: MacKeyFace = .blank
    private var style: MacKeyStyle = .normal

    init(spec: MacKeySpec) {
        self.spec = spec
        super.init(frame: .zero)
        background.isUserInteractionEnabled = false
        background.layer.cornerCurve = .continuous
        addSubview(background)
        for label in [centerLabel, topLabel, bottomLabel] {
            label.isUserInteractionEnabled = false
            addSubview(label)
        }
        iconView.isUserInteractionEnabled = false
        iconView.contentMode = .center
        addSubview(iconView)
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        applyStyle()
    }

    required init?(coder: NSCoder) { nil }

    override var isHighlighted: Bool {
        didSet { applyStyle() }
    }

    func configure(face: MacKeyFace, style: MacKeyStyle, accessibilityName: String) {
        accessibilityLabel = accessibilityName
        accessibilityValue = switch style {
        case .normal: nil
        case .once: "Ativa para a próxima tecla"
        case .locked: "Travada"
        }
        guard face != self.face || style != self.style else { return }
        self.face = face
        self.style = style
        applyFace()
        applyStyle()
        setNeedsLayout()
    }

    private func applyFace() {
        centerLabel.text = nil
        topLabel.text = nil
        bottomLabel.text = nil
        iconView.image = nil
        switch face {
        case let .letter(text), let .text(text):
            centerLabel.text = text
        case let .caption(text, _):
            bottomLabel.text = text
        case let .symbol(top, bottom):
            topLabel.text = top
            bottomLabel.text = bottom
        case let .icon(name, _), let .arrow(name):
            iconView.image = UIImage(systemName: name)
        case let .modifier(symbol, name, _), let .compactModifier(symbol, name):
            topLabel.text = symbol
            bottomLabel.text = name
        case .emojiGlyph:
            iconView.image = emojiGlyph(diameter: MacKeyboardConstants.emojiGlyphDiameter)
        case .blank:
            break
        }
    }

    private func applyStyle() {
        let accent = UIColor(MacKeyboardConstants.accent)
        let foreground = style == .locked ? UIColor(MacKeyboardConstants.accentForeground) : UIColor(MacKeyboardConstants.keyForeground)
        background.backgroundColor = switch (style, isHighlighted) {
        case (.locked, _): accent
        case (_, true): UIColor(MacKeyboardConstants.pressedBackground)
        default: UIColor(MacKeyboardConstants.keyBackground)
        }
        background.layer.borderColor = accent.resolvedColor(with: traitCollection).cgColor
        background.layer.borderWidth = style == .once ? MacKeyboardConstants.onceBorderWidth : 0
        for label in [centerLabel, topLabel, bottomLabel] {
            label.textColor = foreground
        }
        iconView.tintColor = foreground
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyStyle()
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            setNeedsLayout()
        }
    }

    private func emojiGlyph(diameter: CGFloat) -> UIImage {
        MacEmojiGlyph.image(diameter: diameter, isFilled: traitCollection.userInterfaceStyle == .dark)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        background.frame = bounds
        let radius = MacKeyboardConstants.cornerRadius * max(scale, 0.8)
        if outerCorners.isEmpty {
            background.layer.mask = nil
            background.layer.cornerRadius = radius
        } else {
            background.layer.cornerRadius = 0
            let mask = CAShapeLayer()
            mask.path = MacKeyShape.path(in: bounds, radius: radius, outerRadius: outerCornerRadius, outerCorners: outerCorners).cgPath
            background.layer.mask = mask
        }
        let height = bounds.height
        let inset = MacKeyboardConstants.edgeInset * scale
        let captionFont = UIFont.systemFont(ofSize: MacKeyboardConstants.captionFontSize * scale)
        let iconConfiguration = UIImage.SymbolConfiguration(pointSize: MacKeyboardConstants.iconPointSize * scale)
        switch face {
        case .letter:
            centerLabel.font = .systemFont(ofSize: height * MacKeyboardConstants.letterFontRatio)
            centerLabel.sizeToFit()
            centerLabel.center = CGPoint(x: bounds.midX, y: bounds.midY)
        case .text:
            centerLabel.font = .systemFont(ofSize: MacKeyboardConstants.textKeyFontSize * scale)
            centerLabel.sizeToFit()
            centerLabel.center = CGPoint(x: bounds.midX, y: bounds.midY)
        case .symbol:
            let font = UIFont.systemFont(ofSize: height * MacKeyboardConstants.symbolFontRatio)
            place(topLabel, font: font, centerX: bounds.midX, baseline: height * MacKeyboardConstants.symbolTopBaselineRatio)
            place(bottomLabel, font: font, centerX: bounds.midX, baseline: height * MacKeyboardConstants.symbolBottomBaselineRatio)
        case let .icon(_, corner):
            iconView.preferredSymbolConfiguration = iconConfiguration
            iconView.sizeToFit()
            iconView.frame.origin = CGPoint(
                x: corner == .leading ? MacKeyboardConstants.leadingIconInset * scale : bounds.width - inset - iconView.bounds.width,
                y: height - MacKeyboardConstants.iconBottomInset * scale - iconView.bounds.height
            )
        case .arrow:
            iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: MacKeyboardConstants.arrowPointSize * scale)
            iconView.sizeToFit()
            iconView.center = CGPoint(x: bounds.midX, y: bounds.midY)
        case let .caption(_, corner):
            align(bottomLabel, font: captionFont, corner: corner, inset: inset, baseline: height - MacKeyboardConstants.captionBottomInset * scale)
        case let .modifier(_, _, corner):
            let baseline = height - MacKeyboardConstants.captionBottomInset * scale
            align(bottomLabel, font: captionFont, corner: corner, inset: inset, baseline: baseline)
            align(topLabel, font: captionFont, corner: corner, inset: inset, baseline: height * MacKeyboardConstants.modifierSymbolBaselineRatio)
        case .compactModifier:
            let symbolFont = UIFont.systemFont(ofSize: MacKeyboardConstants.compactSymbolFontSize * scale, weight: .medium)
            let nameFont = UIFont.systemFont(ofSize: MacKeyboardConstants.compactNameFontSize * scale)
            let total = symbolFont.lineHeight + nameFont.lineHeight
            let top = (height - total) / 2
            place(topLabel, font: symbolFont, centerX: bounds.midX, baseline: top + symbolFont.ascender)
            place(bottomLabel, font: nameFont, centerX: bounds.midX, baseline: top + symbolFont.lineHeight + nameFont.ascender)
        case .emojiGlyph:
            let diameter = MacKeyboardConstants.emojiGlyphDiameter * scale
            iconView.image = emojiGlyph(diameter: diameter)
            iconView.frame = CGRect(
                x: inset,
                y: height - MacKeyboardConstants.emojiGlyphBottomInset * scale - diameter,
                width: diameter,
                height: diameter
            )
        case .blank:
            break
        }
    }

    private func place(_ label: UILabel, font: UIFont, centerX: CGFloat, baseline: CGFloat) {
        label.font = font
        label.sizeToFit()
        label.frame.origin = CGPoint(x: centerX - label.bounds.width / 2, y: baseline - font.ascender)
    }

    private func align(_ label: UILabel, font: UIFont, corner: MacKeyCorner, inset: CGFloat, baseline: CGFloat) {
        label.font = font
        label.sizeToFit()
        let x = corner == .leading ? inset : bounds.width - inset - label.bounds.width
        label.frame.origin = CGPoint(x: x, y: baseline - font.ascender)
    }
}
