import CryptoKit
import Foundation
import Network
import SidePaneKit

final class CameraSender: @unchecked Sendable {
    private let queue = DispatchQueue(label: CameraConstants.senderQueueLabel, qos: .userInteractive)
    private let connection: NWConnection
    var requestKeyframe: (@Sendable () -> Void)?
    private let onFailure: @Sendable () -> Void
    private var sealer: VideoDatagramSealer
    private var nextFrameID: UInt32 = 0
    private var needsKeyframe = true
    private var isStopped = false

    init(
        host: NWEndpoint.Host,
        port: NWEndpoint.Port,
        cipher: SessionCipher,
        onFailure: @escaping @Sendable () -> Void
    ) {
        let parameters = NWParameters.udp
        parameters.serviceClass = .interactiveVideo
        connection = NWConnection(host: host, port: port, using: parameters)
        sealer = VideoDatagramSealer(cipher: cipher)
        self.onFailure = onFailure
    }

    func start() {
        queue.async { [self] in
            connection.stateUpdateHandler = { [weak self] state in self?.handle(state) }
            connection.start(queue: queue)
        }
    }

    func stop() -> SessionCipher {
        queue.sync { [self] in
            if !isStopped {
                isStopped = true
                connection.stateUpdateHandler = nil
                connection.cancel()
            }
            return sealer.cipher
        }
    }

    func submit(_ frame: CameraEncodedFrame) {
        queue.async { [self] in send(frame) }
    }

    private func handle(_ state: NWConnection.State) {
        switch state {
        case .ready:
            needsKeyframe = true
            requestKeyframe?()
        case .failed(let error):
            NSLog("SidePane: camera connection failed: %@", String(describing: error))
            guard !isStopped else { return }
            onFailure()
        default:
            break
        }
    }

    private func send(_ frame: CameraEncodedFrame) {
        guard !isStopped, connection.state == .ready else { return }
        guard !needsKeyframe || frame.isKeyframe else { return }
        needsKeyframe = false
        let encoded = EncodedFrame(frameID: nextFrameID, captureTimestamp: frame.captureTimestamp, isKeyframe: frame.isKeyframe, data: frame.data)
        let datagrams: [Data]
        do {
            datagrams = try sealer.datagrams(for: encoded)
        } catch {
            NSLog("SidePane: camera sealing failed: %@", String(describing: error))
            needsKeyframe = true
            requestKeyframe?()
            return
        }
        guard !datagrams.isEmpty else {
            needsKeyframe = true
            requestKeyframe?()
            return
        }
        nextFrameID &+= 1
        connection.batch {
            for datagram in datagrams {
                connection.send(content: datagram, completion: .idempotent)
            }
        }
    }
}
