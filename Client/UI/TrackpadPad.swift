import SidePaneKit
import SwiftUI

struct TrackpadPad: View {
    let onInputs: ([InputEvent]) -> Void

    var body: some View {
        TrackpadSurface(onInputs: onInputs)
            .background(
                Color(uiColor: UIColor(hex: UIConstants.panelBackgroundHex)).opacity(TrackpadUIConstants.backgroundOpacity),
                in: RoundedRectangle(cornerRadius: TrackpadUIConstants.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TrackpadUIConstants.cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(TrackpadUIConstants.borderOpacity))
                    .allowsHitTesting(false)
            )
            .accessibilityLabel("Trackpad")
    }
}
