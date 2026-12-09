import AVKit
import UIKit

final class AudioRoutePickerButton: UIView {
    private let picker = AVRoutePickerView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        picker.tintColor = .clear
        picker.activeTintColor = .clear
        picker.prioritizesVideoDevices = false
        picker.translatesAutoresizingMaskIntoConstraints = false
        addSubview(picker)
        NSLayoutConstraint.activate([
            picker.leadingAnchor.constraint(equalTo: leadingAnchor),
            picker.trailingAnchor.constraint(equalTo: trailingAnchor),
            picker.topAnchor.constraint(equalTo: topAnchor),
            picker.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(showRoutes)))
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { nil }

    override func accessibilityActivate() -> Bool {
        showRoutes()
        return true
    }

    @objc private func showRoutes() {
        Self.firstButton(in: picker)?.sendActions(for: .touchUpInside)
    }

    private static func firstButton(in view: UIView) -> UIButton? {
        for subview in view.subviews {
            if let button = subview as? UIButton ?? firstButton(in: subview) {
                return button
            }
        }
        return nil
    }
}
