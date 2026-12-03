import CryptoKit
import Foundation
import Network
import SidePaneKit

final class AudioReceiver: @unchecked Sendable {
    private let queue = DispatchQueue(label: AudioConstants.queueLabel, qos: .userInteractive)
    private let allowedAddress: Data?
    private let clock: SharedClock
    private var opener: AudioDatagramOpener
    private var listener: NWListener?
    private var flow: NWConnection?
    private var decoder: AudioDecoder?
    private var playout: AudioPlayout?
    private var player: AudioPlayer?
    private var statsTimer: DispatchSourceTimer?
    private var latencySum = 0.0
    private var latencyCount = 0

    init(audioKey: SymmetricKey, allowedHost: NWEndpoint.Host, clock: SharedClock) {
        opener = AudioDatagramOpener(opener: SessionOpener(key: audioKey))
        allowedAddress = Self.address(of: allowedHost)
        self.clock = clock
    }

    func start(onReady: @escaping (UInt16?) -> Void) {
        queue.async { [self] in
            tearDown()
            let playout = AudioPlayout()
            do {
                decoder = try AudioDecoder()
                let player = try AudioPlayer(playout: playout)
                try player.start()
                self.player = player
            } catch {
                EventLog.write("audio failed to start: \(error)")
                tearDown()
                onReady(nil)
                return
            }
            self.playout = playout
            let parameters = NWParameters.udp
            parameters.serviceClass = .interactiveVoice
            parameters.allowLocalEndpointReuse = true
            guard let listener = try? NWListener(using: parameters, on: .any) else {
                tearDown()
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
            startStatsTimer()
        }
    }

    func stop() {
        queue.async { [self] in tearDown() }
    }

    private func tearDown() {
        statsTimer?.cancel()
        statsTimer = nil
        listener?.stateUpdateHandler = nil
        listener?.cancel()
        listener = nil
        flow?.cancel()
        flow = nil
        player?.stop()
        player = nil
        playout = nil
        decoder = nil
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
        guard let playout, let decoder, let packet = try? opener.open(datagram), let samples = decoder.decode(packet.payload) else { return }
        playout.push(samples, sequence: packet.sequence)
        guard let capturedAt = clock.hostToClient(packet.captureTimestamp) else { return }
        latencySum += Double(Int64(bitPattern: DispatchTime.now().uptimeNanoseconds &- capturedAt)) / AudioConstants.nanosecondsPerMillisecond
        latencyCount += 1
    }

    private func startStatsTimer() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + AudioConstants.statsInterval, repeating: AudioConstants.statsInterval)
        timer.setEventHandler { [weak self] in self?.logStats() }
        timer.resume()
        statsTimer = timer
    }

    private func logStats() {
        guard let stats = playout?.stats else { return }
        let latency = latencyCount > 0 ? String(format: "%.1f", latencySum / Double(latencyCount)) : "n/a"
        NSLog(
            "SidePane: %@",
            "audio received=\(stats.jitter.received) late=\(stats.jitter.late) concealed=\(stats.jitter.concealed) skipped=\(stats.jitter.skipped) underruns=\(stats.jitter.underruns) target=\(stats.targetDepth) depth=\(stats.depth) capture_to_arrival_ms=\(latency)"
        )
        latencySum = 0
        latencyCount = 0
    }

    private static func address(of host: NWEndpoint.Host) -> Data? {
        switch host {
        case let .ipv4(address): address.rawValue
        case let .ipv6(address): address.asIPv4?.rawValue ?? address.rawValue
        default: nil
        }
    }
}
