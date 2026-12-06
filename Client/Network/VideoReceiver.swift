import Foundation
import Network
import os
import SidePaneKit

final class VideoReceiver {
    private let pipeline: VideoPipeline
    private var listener: NWListener?
    private var flow: NWConnection?
    private var allowedAddress: Data?
    private var probeTally = ProbeTally()
    private let lastDatagram = OSAllocatedUnfairLock(initialState: UInt64(0))

    var lastDatagramAt: UInt64 {
        lastDatagram.withLock { $0 }
    }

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
            if let data, !data.isEmpty {
                let now = DispatchTime.now().uptimeNanoseconds
                self.lastDatagram.withLock { $0 = now }
            }
            if let data, !self.consumeProbe(data) { self.pipeline.ingest(data) }
            guard error == nil else {
                flow.cancel()
                self.flow = nil
                return
            }
            self.receive(on: flow)
        }
    }

    private func consumeProbe(_ data: Data) -> Bool {
        let result = probeTally.record(data)
        if let report = result.finished {
            let line = String(format: "probe phase=%d received=%d expected=%d loss=%.2f%% reordered=%d", report.phaseIndex, report.received, report.expected, report.lossPercent, report.reordered)
            NSLog("SidePane: %@", line)
            Self.appendToProbeLog(line)
        }
        return result.isProbe
    }

    private static func appendToProbeLog(_ line: String) {
        guard let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = directory.appendingPathComponent(NetworkConstants.probeLogFileName)
        let entry = Data("\(Date()) \(line)\n".utf8)
        guard let handle = try? FileHandle(forWritingTo: url) else {
            try? entry.write(to: url)
            return
        }
        handle.seekToEndOfFile()
        handle.write(entry)
        try? handle.close()
    }

    private static func address(of host: NWEndpoint.Host) -> Data? {
        switch host {
        case let .ipv4(address): address.rawValue
        case let .ipv6(address): address.asIPv4?.rawValue ?? address.rawValue
        default: nil
        }
    }
}
