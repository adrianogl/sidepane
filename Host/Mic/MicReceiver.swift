import CryptoKit
import Foundation
import Network
import SidePaneKit

final class MicReceiver: @unchecked Sendable {
    let playout = MicPlayout()
    private let queue = DispatchQueue(label: MicConstants.receiverQueueLabel, qos: .userInteractive)
    private let allowedAddress: Data?
    private let decoder: MicDecoder
    private var opener: AudioDatagramOpener
    private var listener: NWListener?
    private var flow: NWConnection?
    private var statsTimer: DispatchSourceTimer?
    private var isListenerReady = false
    private var latency = LatencyStats(capacity: MicConstants.latencyWindowCapacity)
    private var outputLatency: () -> Double = { 0 }

    init(micKey: SymmetricKey, allowedHost: NWEndpoint.Host) throws {
        opener = AudioDatagramOpener(opener: SessionOpener(key: micKey))
        allowedAddress = Self.address(of: allowedHost)
        decoder = try MicDecoder()
    }

    func start(outputLatency: @escaping () -> Double, onReady: @escaping (UInt16?) -> Void, onFailure: @escaping () -> Void) {
        queue.async { [self] in
            tearDown()
            playout.reset()
            decoder.reset()
            latency = LatencyStats(capacity: MicConstants.latencyWindowCapacity)
            self.outputLatency = outputLatency
            let parameters = NWParameters.udp
            parameters.serviceClass = .interactiveVoice
            parameters.allowLocalEndpointReuse = true
            guard let listener = try? NWListener(using: parameters, on: .any) else {
                onReady(nil)
                return
            }
            self.listener = listener
            listener.newConnectionHandler = { [weak self] flow in self?.accept(flow) }
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                guard let self, let listener, self.listener === listener else { return }
                switch state {
                case .ready:
                    guard !self.isListenerReady else { return }
                    self.isListenerReady = true
                    onReady(listener.port?.rawValue)
                case .failed(let error):
                    NSLog("SidePane: mic listener failed: %@", String(describing: error))
                    let wasReady = self.isListenerReady
                    self.tearDown()
                    if wasReady {
                        onFailure()
                    } else {
                        onReady(nil)
                    }
                default:
                    break
                }
            }
            listener.start(queue: queue)
            startStatsTimer()
        }
    }

    func stop() {
        queue.sync { [self] in tearDown() }
    }

    private func tearDown() {
        isListenerReady = false
        statsTimer?.cancel()
        statsTimer = nil
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil
        flow?.cancel()
        flow = nil
    }

    private func accept(_ newFlow: NWConnection) {
        guard listener != nil,
              let allowedAddress,
              case let .hostPort(host, _) = newFlow.endpoint,
              Self.address(of: host) == allowedAddress
        else {
            newFlow.cancel()
            return
        }
        flow?.cancel()
        flow = newFlow
        newFlow.start(queue: queue)
        receive(on: newFlow)
    }

    private func receive(on flow: NWConnection) {
        flow.receiveMessage { [weak self] data, _, _, error in
            guard let self, self.flow === flow else { return }
            if let data { self.ingest(data) }
            guard error == nil else {
                flow.cancel()
                self.flow = nil
                return
            }
            self.receive(on: flow)
        }
    }

    private func ingest(_ datagram: Data) {
        guard let packet = try? opener.open(datagram), let samples = decoder.decode(packet.payload) else { return }
        playout.push(samples, sequence: packet.sequence)
        let now = DispatchTime.now().uptimeNanoseconds
        guard packet.captureTimestamp != 0, now >= packet.captureTimestamp else { return }
        latency.record(now - packet.captureTimestamp)
    }

    private func startStatsTimer() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + MicConstants.statsInterval, repeating: MicConstants.statsInterval)
        timer.setEventHandler { [weak self] in self?.logStats() }
        timer.resume()
        statsTimer = timer
    }

    private func logStats() {
        let stats = playout.stats
        let output = Double(stats.depth) * MicConstants.frameDurationMilliseconds + outputLatency()
        let arrivalP50 = latency.p50.map { Double($0) / MicConstants.nanosecondsPerMillisecond }
        let arrivalP95 = latency.p95.map { Double($0) / MicConstants.nanosecondsPerMillisecond }
        NSLog(
            "SidePane: %@",
            "mic received=\(stats.jitter.received) late=\(stats.jitter.late) concealed=\(stats.jitter.concealed) skipped=\(stats.jitter.skipped) underruns=\(stats.jitter.underruns) target=\(stats.targetDepth) depth=\(stats.depth) "
                + "capture_to_arrival_ms=\(Self.format(arrivalP50))/p95=\(Self.format(arrivalP95)) output_ms=\(Self.format(output)) "
                + "mouth_to_blackhole_ms=\(Self.format(arrivalP50.map { $0 + output }))/p95=\(Self.format(arrivalP95.map { $0 + output }))"
        )
        latency = LatencyStats(capacity: MicConstants.latencyWindowCapacity)
    }

    private static func format(_ value: Double?) -> String {
        value.map { String(format: "%.1f", $0) } ?? "n/a"
    }

    private static func address(of host: NWEndpoint.Host) -> Data? {
        switch host {
        case let .ipv4(address): address.rawValue
        case let .ipv6(address): address.asIPv4?.rawValue ?? address.rawValue
        default: nil
        }
    }
}
