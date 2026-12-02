import CryptoKit
import Foundation
import Network
import SidePaneKit

final class VideoSender: @unchecked Sendable {
    private let queue = DispatchQueue(label: NetworkConstants.videoQueueLabel, qos: .userInteractive)
    private let connection: NWConnection
    private let requestKeyframe: @Sendable () -> Void
    private let onFailure: () -> Void
    private let onFrameRate: (Double) -> Void
    private var sealer: VideoDatagramSealer
    private var pacingTimer: DispatchSourceTimer?
    private var statsTimer: DispatchSourceTimer?
    private var isReady = false
    private var isStopped = false
    private var needsKeyframe = true
    private var nextFrameID: UInt32 = 0
    private var pending: HostEncodedFrame?
    private var outgoing: [Data] = []
    private var outgoingIndex = 0
    private var burstSize = 0
    private var burstInterval = 0
    private var outgoingFrameSize = 0
    private var outgoingIsKeyframe = false
    private var stats = VideoSenderStats()

    private var isPacing: Bool { outgoingIndex < outgoing.count }

    init(
        host: NWEndpoint.Host,
        port: NWEndpoint.Port,
        videoKey: SymmetricKey,
        requestKeyframe: @escaping @Sendable () -> Void,
        onFailure: @escaping () -> Void,
        onFrameRate: @escaping (Double) -> Void
    ) {
        let parameters = NWParameters.udp
        parameters.serviceClass = .interactiveVideo
        connection = NWConnection(host: host, port: port, using: parameters)
        sealer = VideoDatagramSealer(cipher: SessionCipher(key: videoKey))
        self.requestKeyframe = requestKeyframe
        self.onFailure = onFailure
        self.onFrameRate = onFrameRate
    }

    func start() {
        queue.async { [self] in
            let pacingTimer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
            pacingTimer.setEventHandler { [weak self] in self?.sendNextBurst() }
            pacingTimer.schedule(deadline: .distantFuture)
            pacingTimer.resume()
            self.pacingTimer = pacingTimer

            let statsTimer = DispatchSource.makeTimerSource(queue: queue)
            statsTimer.setEventHandler { [weak self] in self?.logStats() }
            statsTimer.schedule(deadline: .now() + NetworkConstants.statsInterval, repeating: NetworkConstants.statsInterval)
            statsTimer.resume()
            self.statsTimer = statsTimer

            connection.stateUpdateHandler = { [weak self] state in self?.handle(state) }
            connection.start(queue: queue)
        }
    }

    func stop() {
        queue.async { [self] in
            guard !isStopped else { return }
            isStopped = true
            pacingTimer?.cancel()
            statsTimer?.cancel()
            connection.cancel()
            pending = nil
            outgoing.removeAll()
            outgoingIndex = 0
        }
    }

    func submit(_ frame: HostEncodedFrame) {
        queue.async { [self] in accept(frame) }
    }

    func noteKeyframeRequest() {
        queue.async { [self] in stats.keyframeRequests += 1 }
    }

    private func handle(_ state: NWConnection.State) {
        switch state {
        case .ready:
            guard !isReady else { return }
            isReady = true
            needsKeyframe = true
            requestKeyframe()
        case .failed(let error):
            NSLog("SidePane: video connection failed: %@", String(describing: error))
            isReady = false
            guard !isStopped else { return }
            onFailure()
        default:
            break
        }
    }

    private func accept(_ frame: HostEncodedFrame) {
        guard !isStopped else { return }
        stats.encodeDurations.record(frame.encodeDuration)
        guard isReady else { return }
        guard !needsKeyframe || frame.isKeyframe else { return }
        guard isPacing else {
            send(frame)
            return
        }
        guard pending != nil else {
            pending = frame
            return
        }
        pending = nil
        stats.framesDropped += 1
        guard frame.isKeyframe else {
            stats.framesDropped += 1
            needsKeyframe = true
            requestKeyframe()
            return
        }
        pending = frame
    }

    private func send(_ frame: HostEncodedFrame) {
        let encoded = EncodedFrame(frameID: nextFrameID, captureTimestamp: frame.captureTimestamp, isKeyframe: frame.isKeyframe, data: frame.data)
        do {
            outgoing = try sealer.datagrams(for: encoded)
        } catch {
            NSLog("SidePane: video sealing failed: %@", String(describing: error))
            outgoing.removeAll()
            return
        }
        guard !outgoing.isEmpty else { return }
        nextFrameID &+= 1
        if frame.isKeyframe { needsKeyframe = false }
        outgoingIndex = 0
        outgoingFrameSize = frame.data.count
        outgoingIsKeyframe = frame.isKeyframe
        let burstCount = min(NetworkConstants.maxBurstsPerFrame, (outgoing.count + NetworkConstants.singleBurstMaxDatagrams - 1) / NetworkConstants.singleBurstMaxDatagrams)
        burstSize = (outgoing.count + burstCount - 1) / burstCount
        burstInterval = burstCount > 1 ? NetworkConstants.pacingWindowNanoseconds / (burstCount - 1) : 0
        sendNextBurst()
    }

    private func sendNextBurst() {
        guard !isStopped, isPacing else { return }
        let end = min(outgoingIndex + burstSize, outgoing.count)
        let burst = outgoing[outgoingIndex..<end]
        connection.batch {
            for datagram in burst {
                connection.send(content: datagram, completion: .idempotent)
            }
        }
        stats.datagramsSent += burst.count
        outgoingIndex = end
        guard !isPacing else {
            pacingTimer?.schedule(deadline: .now() + .nanoseconds(burstInterval), leeway: NetworkConstants.pacingLeeway)
            return
        }
        finishFrame()
    }

    private func finishFrame() {
        stats.framesSent += 1
        stats.bytesSent += outgoingFrameSize
        if outgoingIsKeyframe { stats.keyframesSent += 1 }
        outgoing.removeAll(keepingCapacity: true)
        outgoingIndex = 0
        guard let next = pending else { return }
        pending = nil
        guard !needsKeyframe || next.isKeyframe else { return }
        send(next)
    }

    private func logStats() {
        let seconds = NetworkConstants.statsIntervalSeconds
        onFrameRate(Double(stats.framesSent) / seconds)
        NSLog(
            "SidePane: stream fps=%.1f mbps=%.2f keyframes=%d keyframe_requests=%d encode_p50_us=%llu encode_p95_us=%llu datagrams=%d dropped=%d",
            Double(stats.framesSent) / seconds,
            Double(stats.bytesSent * 8) / seconds / 1_000_000,
            stats.keyframesSent,
            stats.keyframeRequests,
            (stats.encodeDurations.p50 ?? 0) / 1000,
            (stats.encodeDurations.p95 ?? 0) / 1000,
            stats.datagramsSent,
            stats.framesDropped
        )
        stats = VideoSenderStats()
    }
}
