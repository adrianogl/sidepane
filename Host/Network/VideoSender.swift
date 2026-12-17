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
    private let onRetransmitStats: (Int, Int) -> Void
    private let onPeriodStats: (VideoSenderStats) -> Void
    private var sealer: VideoDatagramSealer
    private var pacingTimer: DispatchSourceTimer?
    private var statsTimer: DispatchSourceTimer?
    private var isReady = false
    private var isStopped = false
    private var needsKeyframe = true
    private var nextFrameID: UInt32 = 0
    private var pending: [HostEncodedFrame] = []
    private var recentFrames: [EncodedFrame] = []
    private var retransmittedFragments: [UInt32: Set<UInt16>] = [:]
    private var outgoingFrame: EncodedFrame?
    private var outgoingCount = 0
    private var outgoingIndex = 0
    private var burstSize = 0
    private var burstInterval = 0
    private var outgoingFrameSize = 0
    private var outgoingIsKeyframe = false
    private var stats = VideoSenderStats()
    private var probe: NetworkProbe?
    private var isProbeRequested = false

    private var isPacing: Bool { outgoingIndex < outgoingCount }

    init(
        host: NWEndpoint.Host,
        port: NWEndpoint.Port,
        controlPath: NWPath?,
        videoKey: SymmetricKey,
        requestKeyframe: @escaping @Sendable () -> Void,
        onFailure: @escaping () -> Void,
        onFrameRate: @escaping (Double) -> Void,
        onRetransmitStats: @escaping (Int, Int) -> Void,
        onPeriodStats: @escaping (VideoSenderStats) -> Void
    ) {
        let parameters = NWParameters.udp(followingControlPath: controlPath, serviceClass: .interactiveVideo)
        connection = NWConnection(host: host, port: port, using: parameters)
        sealer = VideoDatagramSealer(cipher: SessionCipher(key: videoKey))
        self.requestKeyframe = requestKeyframe
        self.onFailure = onFailure
        self.onFrameRate = onFrameRate
        self.onRetransmitStats = onRetransmitStats
        self.onPeriodStats = onPeriodStats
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
            probe?.cancel()
            connection.cancel()
            pending.removeAll()
            recentFrames.removeAll()
            retransmittedFragments.removeAll()
            outgoingFrame = nil
            outgoingCount = 0
            outgoingIndex = 0
        }
    }

    func submit(_ frame: HostEncodedFrame) {
        queue.async { [self] in accept(frame) }
    }

    func startProbe() {
        queue.async { [self] in
            isProbeRequested = true
            guard isReady else { return }
            runProbe()
        }
    }

    private func runProbe() {
        guard isProbeRequested, probe == nil else { return }
        let probe = NetworkProbe(connection: connection, queue: queue) { [weak self] in
            guard let self else { return }
            isProbeRequested = false
            self.probe = nil
            needsKeyframe = true
            requestKeyframe()
        }
        self.probe = probe
        probe.start()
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
            guard !isProbeRequested else {
                runProbe()
                return
            }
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
        guard isReady, !isProbeRequested else { return }
        guard !needsKeyframe || frame.isKeyframe else { return }
        guard isPacing else {
            send(frame)
            return
        }
        guard pending.count >= NetworkConstants.maxPendingFrames else {
            pending.append(frame)
            return
        }
        stats.framesDropped += pending.count
        pending.removeAll()
        guard frame.isKeyframe else {
            stats.framesDropped += 1
            needsKeyframe = true
            requestKeyframe()
            return
        }
        pending.append(frame)
    }

    private func send(_ frame: HostEncodedFrame) {
        let encoded = EncodedFrame(frameID: nextFrameID, captureTimestamp: frame.captureTimestamp, isKeyframe: frame.isKeyframe, data: frame.data)
        let fragmentCount = (frame.data.count + WireConstants.maxVideoPayload - 1) / WireConstants.maxVideoPayload
        guard fragmentCount > 0, fragmentCount <= WireConstants.maxFragmentsPerFrame else { return }
        recentFrames.append(encoded)
        if recentFrames.count > NetworkConstants.retransmitHistoryFrames {
            let evicted = recentFrames.removeFirst()
            retransmittedFragments[evicted.frameID] = nil
        }
        outgoingFrame = encoded
        outgoingCount = fragmentCount
        nextFrameID &+= 1
        if frame.isKeyframe { needsKeyframe = false }
        outgoingIndex = 0
        outgoingFrameSize = frame.data.count
        outgoingIsKeyframe = frame.isKeyframe
        let burstCount = (outgoingCount + NetworkConstants.singleBurstMaxDatagrams - 1) / NetworkConstants.singleBurstMaxDatagrams
        let sendDuration = frame.data.count * 8 * 1_000_000_000 / NetworkConstants.pacingBitsPerSecond
        let window = max(NetworkConstants.pacingWindowNanoseconds, sendDuration)
        burstSize = (outgoingCount + burstCount - 1) / burstCount
        burstInterval = burstCount > 1 ? window / (burstCount - 1) : 0
        if frame.isKeyframe {
            NSLog("SidePane: keyframe bytes=%d datagrams=%d window_us=%d", frame.data.count, fragmentCount, window / 1_000)
        }
        sendNextBurst()
    }

    private func sendNextBurst() {
        guard !isStopped, isPacing, let outgoingFrame else { return }
        let end = min(outgoingIndex + burstSize, outgoingCount)
        let burst: [Data]
        do {
            burst = try sealer.datagrams(for: outgoingFrame, fragments: (outgoingIndex..<end).map { UInt16($0) })
        } catch {
            NSLog("SidePane: video sealing failed: %@", String(describing: error))
            outgoingIndex = outgoingCount
            finishFrame()
            return
        }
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

    func retransmit(frameID: UInt32, fragments: [UInt16]) {
        queue.async { [self] in
            guard !isStopped, isReady, let frame = recentFrames.last(where: { $0.frameID == frameID }) else { return }
            stats.nacks += 1
            let alreadySent = retransmittedFragments[frameID, default: []]
            stats.datagramsRetransmittedAgain += fragments.filter(alreadySent.contains).count
            retransmittedFragments[frameID, default: []].formUnion(fragments)
            let datagrams: [Data]
            do {
                datagrams = try sealer.datagrams(for: frame, fragments: fragments.isEmpty ? nil : fragments)
            } catch {
                return
            }
            connection.batch {
                for datagram in datagrams {
                    connection.send(content: datagram, completion: .idempotent)
                }
            }
            stats.datagramsRetransmitted += datagrams.count
        }
    }

    private func finishFrame() {
        stats.framesSent += 1
        stats.bytesSent += outgoingFrameSize
        if outgoingIsKeyframe { stats.keyframesSent += 1 }
        outgoingFrame = nil
        outgoingCount = 0
        outgoingIndex = 0
        if needsKeyframe {
            pending.removeAll { !$0.isKeyframe }
        }
        guard !pending.isEmpty else { return }
        send(pending.removeFirst())
    }

    private func logStats() {
        let seconds = NetworkConstants.statsIntervalSeconds
        onFrameRate(Double(stats.framesSent) / seconds)
        onRetransmitStats(stats.datagramsSent + stats.datagramsRetransmitted, stats.datagramsRetransmitted)
        onPeriodStats(stats)
        NSLog(
            "SidePane: stream fps=%.1f mbps=%.2f keyframes=%d keyframe_requests=%d retransmitted=%d nacks=%d again=%d encode_p50_us=%llu encode_p95_us=%llu datagrams=%d dropped=%d",
            Double(stats.framesSent) / seconds,
            Double(stats.bytesSent * 8) / seconds / 1_000_000,
            stats.keyframesSent,
            stats.keyframeRequests,
            stats.datagramsRetransmitted,
            stats.nacks,
            stats.datagramsRetransmittedAgain,
            (stats.encodeDurations.p50 ?? 0) / 1000,
            (stats.encodeDurations.p95 ?? 0) / 1000,
            stats.datagramsSent,
            stats.framesDropped
        )
        stats = VideoSenderStats()
    }
}
