import CryptoKit
import Foundation
import Network
import SidePaneKit

final class CameraReceiver: @unchecked Sendable {
    private let queue = DispatchQueue(label: CameraConstants.receiverQueueLabel, qos: .userInteractive)
    private let allowedAddress: Data?
    private let requestKeyframe: () -> Void
    private var opener: VideoDatagramOpener
    private var muxer = MPEGTSMuxer()
    private var localStream: CameraLocalStream?
    private var needsKeyframe = true
    private var keyframeGate = KeyframeRequestGate()
    private var listener: NWListener?
    private var flow: NWConnection?
    private var expiryTimer: DispatchSourceTimer?
    private var isStopped = false

    init(allowedHost: NWEndpoint.Host, opener sessionOpener: SessionOpener, requestKeyframe: @escaping () -> Void) {
        allowedAddress = Self.address(of: allowedHost)
        opener = VideoDatagramOpener(opener: sessionOpener)
        self.requestKeyframe = requestKeyframe
    }

    func start(onReady: @escaping (UInt16?) -> Void) {
        queue.async { [self] in
            let parameters = NWParameters.udp
            parameters.serviceClass = .interactiveVideo
            parameters.allowLocalEndpointReuse = true
            guard !isStopped, let listener = try? NWListener(using: parameters, on: .any) else {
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
            let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
            timer.schedule(deadline: .now() + CameraConstants.expiryInterval, repeating: CameraConstants.expiryInterval, leeway: CameraConstants.expiryLeeway)
            timer.setEventHandler { [weak self] in self?.expire() }
            timer.resume()
            expiryTimer = timer
            localStream = CameraLocalStream(queue: queue) { [weak self] in self?.askForKeyframe(.loss) }
        }
    }

    func stop() -> SessionOpener {
        queue.sync { [self] in
            defer { shutDown() }
            return opener.sessionOpener
        }
    }

    private func shutDown() {
        guard !isStopped else { return }
        isStopped = true
        expiryTimer?.cancel()
        expiryTimer = nil
        listener?.stateUpdateHandler = nil
        listener?.cancel()
        listener = nil
        flow?.cancel()
        flow = nil
        localStream?.stop()
        localStream = nil
    }

    private func accept(_ newFlow: NWConnection) {
        guard !isStopped,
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
            guard let self, self.flow === flow, !self.isStopped else { return }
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
        guard let events = try? opener.ingest(datagram, now: .now) else { return }
        handle(events)
    }

    private func expire() {
        guard !isStopped else { return }
        handle(opener.expire(now: .now))
        askForKeyframe(.periodic)
    }

    private func handle(_ events: [ReassemblyEvent]) {
        for event in events {
            switch event {
            case let .frame(frame):
                if frame.isKeyframe { keyframeGate.keyframeReceived() }
                forward(frame)
            case .lost:
                needsKeyframe = true
                askForKeyframe(.loss)
            case .nack:
                break
            }
        }
    }

    private func forward(_ frame: EncodedFrame) {
        if needsKeyframe, !frame.isKeyframe {
            askForKeyframe(.stillWaiting)
            return
        }
        guard let accessUnit = HEVCAnnexB.accessUnit(fromLengthPrefixed: frame.data) else {
            NSLog("SidePane: camera frame %u is malformed", frame.frameID)
            needsKeyframe = true
            askForKeyframe(.loss)
            return
        }
        needsKeyframe = false
        let datagrams = muxer.datagrams(accessUnit: accessUnit, isKeyframe: frame.isKeyframe, timestamp: DispatchTime.now().uptimeNanoseconds)
        localStream?.send(datagrams)
    }

    private func askForKeyframe(_ reason: CameraKeyframeReason) {
        guard keyframeGate.shouldRequest(now: DispatchTime.now().uptimeNanoseconds, minimumInterval: reason.minimumInterval) else { return }
        requestKeyframe()
    }

    private static func address(of host: NWEndpoint.Host) -> Data? {
        switch host {
        case let .ipv4(address): address.rawValue
        case let .ipv6(address): address.asIPv4?.rawValue ?? address.rawValue
        default: nil
        }
    }
}
