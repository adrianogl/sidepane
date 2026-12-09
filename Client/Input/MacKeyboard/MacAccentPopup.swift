import UIKit

final class MacAccentPopup: UIView {
    private var labels: [UILabel] = []
    private var characters: [Character] = []
    private(set) var selectedIndex: Int?

    var selectedCharacter: Character? {
        selectedIndex.map { characters[$0] }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(MacKeyboardConstants.keyBackground)
        layer.cornerRadius = MacKeyboardConstants.cornerRadius
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 2)
    }

    required init?(coder: NSCoder) { nil }

    func show(_ variants: [Character], above key: CGRect, in container: CGRect) {
        labels.forEach { $0.removeFromSuperview() }
        characters = variants
        labels = variants.map { character in
            let label = UILabel()
            label.text = String(character)
            label.textAlignment = .center
            label.font = .systemFont(ofSize: MacKeyboardConstants.accentFontSize)
            label.layer.cornerRadius = MacKeyboardConstants.cornerRadius - 2
            label.layer.cornerCurve = .continuous
            label.clipsToBounds = true
            addSubview(label)
            return label
        }
        let keyWidth = MacKeyboardConstants.accentPopupKeyWidth
        let width = keyWidth * CGFloat(variants.count)
        let x = min(max(key.minX, container.minX + MacKeyboardConstants.sidePadding), container.maxX - width - MacKeyboardConstants.sidePadding)
        frame = CGRect(x: x, y: key.minY - MacKeyboardConstants.accentPopupHeight - 4, width: width, height: MacKeyboardConstants.accentPopupHeight)
        for (index, label) in labels.enumerated() {
            label.frame = CGRect(x: CGFloat(index) * keyWidth, y: 0, width: keyWidth, height: bounds.height).insetBy(dx: 3, dy: 3)
        }
        selectedIndex = 0
        isHidden = false
        superview?.bringSubviewToFront(self)
        restyle()
    }

    func select(at location: CGPoint, in view: UIView) {
        let local = convert(location, from: view)
        let index = Int(local.x / MacKeyboardConstants.accentPopupKeyWidth)
        selectedIndex = min(max(index, 0), characters.count - 1)
        restyle()
    }

    private func restyle() {
        for (index, label) in labels.enumerated() {
            let selected = index == selectedIndex
            label.backgroundColor = selected ? UIColor(MacKeyboardConstants.accent) : .clear
            label.textColor = selected ? .white : UIColor(MacKeyboardConstants.keyForeground)
        }
    }
}
