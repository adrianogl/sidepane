import AVFoundation
import SwiftUI

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let lens: CameraLens

    func makeUIView(context: Context) -> CameraPreviewView {
        let view = CameraPreviewView()
        view.attach(session, lens: lens)
        return view
    }

    func updateUIView(_ uiView: CameraPreviewView, context: Context) {
        uiView.attach(session, lens: lens)
    }
}
