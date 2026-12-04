import UIKit

final class PencilTapHandler: NSObject, UIPencilInteractionDelegate {
    var onSecondaryClick: ((CGPoint?) -> Void)?

    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
        guard UIPencilInteraction.preferredTapAction != .ignore else { return }
        onSecondaryClick?(tap.hoverPose?.location)
    }
}
