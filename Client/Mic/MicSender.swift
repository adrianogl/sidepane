import Foundation
import Network
import SidePaneKit

final class MicSender: @unchecked Sendable {
    private let queue = DispatchQueue(label: MicConstants.senderQueueLabel, qos: .userInteractive)
    private let host: NWEndpoint.Host
    private var sealer: AudioDatagramSealer
    private var sequence: UInt32 = 0
    private var connection: NWConnection?
    private var onFailure: (@Sendable () -> Void)?
    private var sentPackets = 0
    private var sentBytes = 0

    init(host: NWEndpoint.Host, cipher: SessionCipher) {
        self.host = host
        sealer = AudioDatagramSealer(cipher: cipher)
    }

    func start(port: UInt16, onFailure: @escaping @Sendable () -> Void) throws {
        guard port != 0, let endpointPort = NWEndpoint.Port(rawValue: port) else { throw MicError.invalidPort }
        let parameters = NWParameters.udp
        parameters.serviceClass = .interactiveVoice
        let connection = NWConnection(host: host, port: endpointPort, using: parameters)
        queue.sync {
            cancelConnection()
            self.connection = connection
            self.onFailure = onFailure
            connection.stateUpdateHandler = { [weak self, weak connection] state in
                guard let self, let connection else { return }
                self.handle(state, of: connection)
            }
            connection.start(queue: queue)
        }
    }

    func stop() {
        queue.sync {
            cancelConnection()
            onFailure = nil
        }
    }

    func send(_ payload: Data, captureTimestamp: UInt64) {
        queue.async { [self] in
            guard let connection, connection.state == .ready else { return }
            let packet = AudioPacket(sequence: sequence, captureTimestamp: captureTimestamp, payload: payload)
            let datagram: Data?
            do {
                datagram = try sealer.datagram(for: packet)
            } catch {
                EventLog.write("mic sealing failed: \(error)")
                return
            }
            guard let datagram else { return }
            sequence &+= 1
            sentPackets += 1
            sentBytes += datagram.count
            connection.send(content: datagram, completion: .idempotent)
        }
    }

    func takeStats() -> (packets: Int, bytes: Int) {
        queue.sync {
            defer {
                sentPackets = 0
                sentBytes = 0
            }
            return (sentPackets, sentBytes)
        }
    }

    private func handle(_ state: NWConnection.State, of connection: NWConnection) {
        guard self.connection === connection, case let .failed(error) = state else { return }
        EventLog.write("mic connection failed: \(error)")
        let onFailure = onFailure
        cancelConnection()
        onFailure?()
    }

    private func cancelConnection() {
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
    }
}
