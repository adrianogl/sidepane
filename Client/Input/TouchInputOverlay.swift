import SwiftUI

struct TouchInputOverlay: UIViewRepresentable {
    let view: TouchInputView

    func makeUIView(context: Context) -> TouchInputView { view }

    func updateUIView(_ uiView: TouchInputView, context: Context) {}
}
