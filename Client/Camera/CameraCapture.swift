import AVFoundation
import Foundation

final class CameraCapture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let queue: DispatchQueue
    private let rotationCoordinator: AVCaptureDevice.RotationCoordinator
    private let onSample: (CMSampleBuffer) -> Void
    private let onFailure: @Sendable () -> Void
    private var rotationObservation: NSKeyValueObservation?
    private var errorObserver: NSObjectProtocol?

    init(queue: DispatchQueue, onSample: @escaping (CMSampleBuffer) -> Void, onFailure: @escaping @Sendable () -> Void) throws {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            throw CameraError.noFrontCamera
        }
        self.queue = queue
        self.onSample = onSample
        self.onFailure = onFailure
        rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        super.init()
        try configure(device: device)
    }

    deinit {
        rotationObservation?.invalidate()
        if let errorObserver {
            NotificationCenter.default.removeObserver(errorObserver)
        }
    }

    var previewSession: AVCaptureSession { session }

    func start() {
        let session = session
        queue.async { session.startRunning() }
    }

    func stop() {
        let session = session
        queue.async { session.stopRunning() }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onSample(sampleBuffer)
    }

    private func configure(device: AVCaptureDevice) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.automaticallyConfiguresApplicationAudioSession = false
        session.sessionPreset = session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
        let input: AVCaptureDeviceInput
        do {
            input = try AVCaptureDeviceInput(device: device)
        } catch {
            throw CameraError.configurationFailed
        }
        guard session.canAddInput(input) else { throw CameraError.configurationFailed }
        session.addInput(input)
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: CameraConstants.pixelFormat]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else { throw CameraError.configurationFailed }
        session.addOutput(output)
        if session.isMultitaskingCameraAccessSupported {
            session.isMultitaskingCameraAccessEnabled = true
        }
        lockFrameRate(of: device)
        applyRotation()
        rotationObservation = rotationCoordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.new]) { [weak self] _, _ in
            self?.queue.async { self?.applyRotation() }
        }
        errorObserver = NotificationCenter.default.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] notification in
            NSLog("SidePane: camera runtime error %@", String(describing: notification.userInfo?[AVCaptureSessionErrorKey]))
            self?.onFailure()
        }
    }

    private func lockFrameRate(of device: AVCaptureDevice) {
        let duration = CMTime(value: 1, timescale: CameraConstants.frameRate)
        let supported = device.activeFormat.videoSupportedFrameRateRanges.contains {
            $0.minFrameDuration <= duration && duration <= $0.maxFrameDuration
        }
        guard supported, (try? device.lockForConfiguration()) != nil else { return }
        device.activeVideoMinFrameDuration = duration
        device.activeVideoMaxFrameDuration = duration
        device.unlockForConfiguration()
    }

    private func applyRotation() {
        let angle = rotationCoordinator.videoRotationAngleForHorizonLevelCapture
        guard let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(angle) else { return }
        connection.videoRotationAngle = angle
    }
}
