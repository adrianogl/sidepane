import Foundation
import Network

final class CameraLocalStream {
    private let queue: DispatchQueue
    private let onReady: () -> Void
    private var connection: NWConnection?
    private var isFailing = false
    private var lastFailure: UInt64 = 0

    init(queue: DispatchQueue, onReady: @escaping () -> Void) {
        self.queue = queue
        self.onReady = onReady
    }

    func send(_ datagrams: [Data]) {
        let connection = connection ?? open()
        for datagram in datagrams {
            connection.send(content: datagram, completion: .contentProcessed { [weak self] error in
                self?.sendFinished(error, on: connection)
            })
        }
    }

    func stop() {
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
    }

    private func open() -> NWConnection {
        let connection = NWConnection(
            host: NWEndpoint.Host(CameraConstants.localStreamHost),
            port: CameraConstants.localStreamPort,
            using: .udp
        )
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection, self.connection === connection else { return }
            switch state {
            case .ready:
                onReady()
            case let .failed(error):
                NSLog("SidePane: camera local stream failed: %@", String(describing: error))
                stop()
            default:
                break
            }
        }
        self.connection = connection
        connection.start(queue: queue)
        return connection
    }

    private func sendFinished(_ error: NWError?, on connection: NWConnection) {
        guard self.connection === connection else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        guard let error else {
            if isFailing, now - lastFailure >= CameraConstants.localStreamRecoveryInterval {
                isFailing = false
                NSLog("SidePane: camera local stream delivering to %@", CameraConstants.localStreamURL)
                onReady()
            }
            return
        }
        lastFailure = now
        guard !isFailing else { return }
        isFailing = true
        NSLog("SidePane: camera local stream send failed: %@", String(describing: error))
    }
}
