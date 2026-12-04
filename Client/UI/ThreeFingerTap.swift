import SwiftUI

struct ThreeFingerTap: UIViewRepresentable {
    let isSuppressed: () -> Bool
    let onHold: () -> Void
    let action: () -> Void

    func makeUIView(context: Context) -> ThreeFingerTapAnchor {
        let anchor = ThreeFingerTapAnchor()
        anchor.isUserInteractionEnabled = false
        anchor.onTap = action
        anchor.onHold = onHold
        anchor.isSuppressed = isSuppressed
        return anchor
    }

    func updateUIView(_ anchor: ThreeFingerTapAnchor, context: Context) {
        anchor.onTap = action
        anchor.onHold = onHold
        anchor.isSuppressed = isSuppressed
    }
}
