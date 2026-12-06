import Network

final class LocalRouteProbe: @unchecked Sendable {
    private let queue = DispatchQueue(label: NetworkConstants.localProbeQueueLabel)
    private var connection: NWConnection?
    private var continuation: CheckedContinuation<Bool, Never>?

    func check(_ endpoint: NWEndpoint) async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async { self.start(endpoint, continuation: continuation) }
        }
    }

    func cancel() {
        queue.async { self.finish(false) }
    }

    private func start(_ endpoint: NWEndpoint, continuation: CheckedContinuation<Bool, Never>) {
        finish(false)
        self.continuation = continuation
        let parameters = NWParameters(tls: nil, tcp: NWProtocolTCP.Options())
        parameters.prohibitedInterfaceTypes = [.other, .cellular]
        let connection = NWConnection(to: endpoint, using: parameters)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready: self?.finish(true)
            case .failed, .waiting: self?.finish(false)
            default: break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + NetworkConstants.localProbeTimeout) { [weak self, weak connection] in
            guard let self, let connection, self.connection === connection else { return }
            self.finish(false)
        }
    }

    private func finish(_ reachable: Bool) {
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        continuation?.resume(returning: reachable)
        continuation = nil
    }
}
