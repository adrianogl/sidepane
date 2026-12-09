import UIKit

final class MacWaveformView: UIView {
    var scale: CGFloat = 1 {
        didSet { if scale != oldValue { setNeedsLayout() } }
    }
    private var levels = [CGFloat](repeating: MacKeyboardConstants.waveformRestingLevel, count: MacKeyboardConstants.waveformBarCount)
    private let bars: [CALayer]

    override init(frame: CGRect) {
        bars = (0..<MacKeyboardConstants.waveformBarCount).map { _ in CALayer() }
        super.init(frame: frame)
        isUserInteractionEnabled = false
        for bar in bars {
            layer.addSublayer(bar)
        }
        recolor()
    }

    required init?(coder: NSCoder) { nil }

    func reset() {
        levels = levels.map { _ in MacKeyboardConstants.waveformRestingLevel }
        setNeedsLayout()
    }

    func push(_ level: Float) {
        levels.removeFirst()
        levels.append(max(MacKeyboardConstants.waveformRestingLevel, CGFloat(level)))
        setNeedsLayout()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        recolor()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let barWidth = MacKeyboardConstants.waveformBarWidth * scale
        let gap = MacKeyboardConstants.waveformBarGap * scale
        let maxHeight = min(bounds.height, MacKeyboardConstants.waveformMaxHeight * scale)
        let total = CGFloat(bars.count) * barWidth + CGFloat(bars.count - 1) * gap
        var x = (bounds.width - total) / 2
        CATransaction.begin()
        CATransaction.setAnimationDuration(MacKeyboardConstants.waveformAnimationDuration)
        for (bar, level) in zip(bars, levels) {
            let height = max(barWidth, maxHeight * level)
            bar.frame = CGRect(x: x, y: (bounds.height - height) / 2, width: barWidth, height: height)
            bar.cornerRadius = barWidth / 2
            x += barWidth + gap
        }
        CATransaction.commit()
    }

    private func recolor() {
        let color = UIColor(MacKeyboardConstants.accent).resolvedColor(with: traitCollection).cgColor
        bars.forEach { $0.backgroundColor = color }
    }
}
