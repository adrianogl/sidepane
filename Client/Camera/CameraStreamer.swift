import AVFoundation
import CryptoKit
import Foundation
import Network
import SidePaneKit

final class CameraStreamer {
    private let queue = DispatchQueue(label: CameraConstants.captureQueueLabel, qos: .userInteractive)
    private let encoder: CameraEncoder
    private let sender: CameraSender
    let port: UInt16
    private let capture: CameraCapture

    init(host: NWEndpoint.Host, port: UInt16, cipher: SessionCipher, lens: CameraLens, onFailure: @escaping @Sendable () -> Void) throws {
        guard let endpointPort = NWEndpoint.Port(rawValue: port), port != 0 else { throw CameraError.invalidPort }
        let sender = CameraSender(host: host, port: endpointPort, cipher: cipher, onFailure: onFailure)
        let encoder = try CameraEncoder(onFrame: { [weak sender] frame in sender?.submit(frame) }, onFailure: onFailure)
        sender.requestKeyframe = { [weak encoder] in encoder?.requestKeyframe() }
        self.sender = sender
        self.port = port
        self.encoder = encoder
        capture = try CameraCapture(lens: lens, queue: queue, onSample: { [weak encoder] sampleBuffer in encoder?.encode(sampleBuffer) }, onFailure: onFailure)
    }

    var previewSession: AVCaptureSession { capture.previewSession }

    var lens: CameraLens { capture.lens }

    func switchLens(to lens: CameraLens, completion: @escaping (CameraLens) -> Void) {
        capture.switchLens(to: lens) { [weak encoder] active in
            encoder?.requestKeyframe()
            completion(active)
        }
    }

    func start() {
        sender.start()
        capture.start()
    }

    func stop() -> SessionCipher {
        capture.stop()
        let cipher = sender.stop()
        let encoder = encoder
        queue.async { encoder.invalidate() }
        return cipher
    }

    func requestKeyframe() {
        encoder.requestKeyframe()
    }
}
