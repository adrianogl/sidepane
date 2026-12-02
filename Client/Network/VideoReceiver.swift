import Foundation
import Network

final class VideoReceiver {
    private let pipeline: VideoPipeline
    private var listener: NWListener?
    private var flow: NWConnection?
    private var allowedAddress: Data?

    init(pipeline: VideoPipeline) {
        self.pipeline = pipeline
    }

    func start(onReady: @escaping (UInt16?) -> Void) {
        let queue = pipeline.queue
        queue.async { [self] in
            let parameters = NWParameters.udp
            parameters.serviceClass = .interactiveVideo
            parameters.allowLocalEndpointReuse = true
            guard let listener = try? NWListener(using: parameters, on: .any) else {
                onReady(nil)
                return
            }
            self.listener = listener
            listener.newConnectionHandler = { [weak self] flow in self?.accept(flow) }
            listener.stateUpdateHandler = { [weak listener] state in
                switch state {
                case .ready: onReady(listener?.port?.rawValue)
                case .failed: onReady(nil)
                default: break
                }
            }
            listener.start(queue: queue)
        }
    }

    func stop() {
        pipeline.queue.async { [self] in
            listener?.stateUpdateHandler = nil
            listener?.cancel()
            listener = nil
            flow?.cancel()
            flow = nil
            allowedAddress = nil
        }
    }

    func acceptFlows(from host: NWEndpoint.Host) {
        pipeline.queue.async { [self] in allowedAddress = Self.address(of: host) }
    }

    private func accept(_ newFlow: NWConnection) {
        guard let allowedAddress,
              case let .hostPort(host, _) = newFlow.endpoint,
              Self.address(of: host) == allowedAddress
        else {
            newFlow.cancel()
            return
        }
        flow?.cancel()
        flow = newFlow
        newFlow.start(queue: pipeline.queue)
        receive(on: newFlow)
    }

    private func receive(on flow: NWConnection) {
        flow.receiveMessage { [weak self] data, _, _, error in
            guard let self, self.flow === flow else { return }
            if let data { self.pipeline.ingest(data) }
            guard error == nil else {
                flow.cancel()
                self.flow = nil
                return
            }
            self.receive(on: flow)
        }
    }

    private static func address(of host: NWEndpoint.Host) -> Data? {
        switch host {
        case let .ipv4(address): address.rawValue
        case let .ipv6(address): address.asIPv4?.rawValue ?? address.rawValue
        default: nil
        }
    }
}
