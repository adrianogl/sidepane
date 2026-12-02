import SwiftUI

struct ThreeFingerTap: UIViewRepresentable {
    let action: () -> Void

    func makeUIView(context: Context) -> ThreeFingerTapAnchor {
        let anchor = ThreeFingerTapAnchor()
        anchor.isUserInteractionEnabled = false
        anchor.onTap = action
        return anchor
    }

    func updateUIView(_ anchor: ThreeFingerTapAnchor, context: Context) {
        anchor.onTap = action
    }
}
