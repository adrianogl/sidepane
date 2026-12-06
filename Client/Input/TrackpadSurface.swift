import SidePaneKit
import SwiftUI

struct TrackpadSurface: UIViewRepresentable {
    let onInputs: ([InputEvent]) -> Void
    var onThreeFingerTap: (() -> Void)?

    func makeUIView(context: Context) -> TrackpadSurfaceView {
        let view = TrackpadSurfaceView()
        view.onInputs = onInputs
        view.onThreeFingerTap = onThreeFingerTap
        return view
    }

    func updateUIView(_ view: TrackpadSurfaceView, context: Context) {
        view.onInputs = onInputs
        view.onThreeFingerTap = onThreeFingerTap
    }

    static func dismantleUIView(_ view: TrackpadSurfaceView, coordinator: ()) {
        view.reset()
    }
}
