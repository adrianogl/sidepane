import UIKit

final class ThreeFingerTapAnchor: UIView, UIGestureRecognizerDelegate {
    var onTap: (() -> Void)?
    var onHold: (() -> Void)?
    var isSuppressed: () -> Bool = { false }
    private let feedback = UIImpactFeedbackGenerator(style: .medium)
    private lazy var recognizer: UITapGestureRecognizer = {
        let recognizer = UITapGestureRecognizer(target: self, action: #selector(tapped))
        recognizer.numberOfTouchesRequired = UIConstants.hudTogglePointerCount
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.delegate = self
        return recognizer
    }()
    private lazy var holdRecognizer: UILongPressGestureRecognizer = {
        let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
        recognizer.numberOfTouchesRequired = UIConstants.hudHoldPointerCount
        recognizer.minimumPressDuration = UIConstants.hudHoldDuration
        recognizer.allowableMovement = UIConstants.hudHoldAllowableMovement
        recognizer.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.delegate = self
        return recognizer
    }()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        let gestures: [UIGestureRecognizer] = ClientDevice.current.isPhone ? [recognizer, holdRecognizer] : [recognizer]
        for gesture in gestures {
            gesture.view?.removeGestureRecognizer(gesture)
            window?.addGestureRecognizer(gesture)
        }
    }

    @objc private func tapped() {
        onTap?()
    }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        feedback.impactOccurred()
        onHold?()
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer === recognizer || gestureRecognizer === holdRecognizer
            ? !isSuppressed()
            : super.gestureRecognizerShouldBegin(gestureRecognizer)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }
}
