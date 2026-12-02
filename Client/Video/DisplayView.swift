import SwiftUI

struct DisplayView: UIViewRepresentable {
    let view: VideoDisplayView

    func makeUIView(context: Context) -> VideoDisplayView { view }

    func updateUIView(_ uiView: VideoDisplayView, context: Context) {}
}
