import AVFoundation
import UIKit

final class CameraPreviewView: UIView {
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private var lens: CameraLens?
    private var attachedSession: AVCaptureSession?
    private static let attachQueue = DispatchQueue(label: CameraConstants.previewAttachQueueLabel, qos: .userInitiated)

    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    private var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    func attach(_ session: AVCaptureSession, lens: CameraLens) {
        guard attachedSession !== session || self.lens != lens else { return }
        self.lens = lens
        previewLayer.videoGravity = .resizeAspectFill
        guard attachedSession !== session else {
            configure(for: session, lens: lens)
            return
        }
        attachedSession = session
        nonisolated(unsafe) let layer = previewLayer
        nonisolated(unsafe) let target = session
        Self.attachQueue.async { [weak self] in
            layer.session = target
            DispatchQueue.main.async {
                guard let self, self.attachedSession === target, let lens = self.lens else { return }
                self.configure(for: target, lens: lens)
            }
        }
    }

    private func configure(for session: AVCaptureSession, lens: CameraLens) {
        configureMirroring(lens.isMirrored)
        configureRotation(for: session)
    }

    private func configureMirroring(_ isMirrored: Bool) {
        guard let connection = previewLayer.connection else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        if connection.isVideoMirroringSupported {
            connection.isVideoMirrored = isMirrored
        }
    }

    private func configureRotation(for session: AVCaptureSession) {
        rotationObservation?.invalidate()
        rotationObservation = nil
        rotationCoordinator = nil
        guard let device = session.inputs.compactMap({ ($0 as? AVCaptureDeviceInput)?.device }).first else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        rotationCoordinator = coordinator
        applyRotation()
        rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.applyRotation() }
        }
    }

    private func applyRotation() {
        guard let angle = rotationCoordinator?.videoRotationAngleForHorizonLevelPreview,
              let connection = previewLayer.connection,
              connection.isVideoRotationAngleSupported(angle) else { return }
        connection.videoRotationAngle = angle
    }
}
