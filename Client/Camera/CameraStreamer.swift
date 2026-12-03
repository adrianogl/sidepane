import CryptoKit
import Foundation
import Network

final class CameraStreamer {
    private let queue = DispatchQueue(label: CameraConstants.captureQueueLabel, qos: .userInteractive)
    private let encoder: CameraEncoder
    private let sender: CameraSender
    private let capture: CameraCapture

    init(host: NWEndpoint.Host, port: UInt16, videoKey: SymmetricKey, onFailure: @escaping @Sendable () -> Void) throws {
        guard let endpointPort = NWEndpoint.Port(rawValue: port), port != 0 else { throw CameraError.invalidPort }
        let sender = CameraSender(host: host, port: endpointPort, videoKey: videoKey, onFailure: onFailure)
        let encoder = try CameraEncoder(onFrame: { [weak sender] frame in sender?.submit(frame) }, onFailure: onFailure)
        sender.requestKeyframe = { [weak encoder] in encoder?.requestKeyframe() }
        self.sender = sender
        self.encoder = encoder
        capture = try CameraCapture(queue: queue, onSample: { [weak encoder] sampleBuffer in encoder?.encode(sampleBuffer) }, onFailure: onFailure)
    }

    func start() {
        sender.start()
        capture.start()
    }

    func stop() {
        capture.stop()
        sender.stop()
        let encoder = encoder
        queue.async { encoder.invalidate() }
    }

    func requestKeyframe() {
        encoder.requestKeyframe()
    }
}
