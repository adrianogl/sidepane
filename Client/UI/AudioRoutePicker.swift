import SwiftUI

struct AudioRoutePicker: UIViewRepresentable {
    let accessibilityLabel: String

    func makeUIView(context: Context) -> AudioRoutePickerButton {
        AudioRoutePickerButton()
    }

    func updateUIView(_ uiView: AudioRoutePickerButton, context: Context) {
        uiView.accessibilityLabel = accessibilityLabel
    }
}
