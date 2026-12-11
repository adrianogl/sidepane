import AVFoundation
import CryptoKit
import Foundation
import Network
import SidePaneKit

final class HostConnection: @unchecked Sendable {
    let endpoint: NWEndpoint
    private var mode: HostConnectionMode
    var knownHosts: [SavedHost] = []
    var connectTimeout = NetworkConstants.connectTimeout
    var wantsAudio = true
    var cameraLens = CameraLens.front
    private var cameraIntent = MediaIntent()
    private var micIntent = MediaIntent()
    var isAutomatic = false
    var role = SessionRole.screen
    private var pendingStream: PendingStream?

    private var pongTimeoutNanoseconds: UInt64 {
        HostAddress(endpoint: endpoint)?.isTailscale == true ? NetworkConstants.tailscalePongTimeoutNanoseconds : NetworkConstants.pongTimeoutNanoseconds
    }
    private let identity: ClientIdentity
    private let display: ClientDisplay
    private var displayTracker = DisplayChangeTracker()
    private var displayRequestedAt: ContinuousClock.Instant?
    private var helloDisplay: ClientDisplay
    private let pipeline: VideoPipeline
    private let clock: SharedClock
    private let onEvent: (HostConnection, HostConnectionEvent) -> Void
    private let queue = DispatchQueue(label: NetworkConstants.controlQueueLabel, qos: .userInitiated)
    private var connection: NWConnection?
    private var receiver: VideoReceiver?
    private var deframer = ControlDeframer()
    private var phase = HostConnectionPhase.idle
    private var cipher: SessionCipher?
    private var opener: SessionOpener?
    private var pingTimer: DispatchSourceTimer?
    private var timeout: DispatchWorkItem?
    private var lastPongAt: UInt64 = 0
    private var videoPort: UInt16 = 0
    private var clientNonce = Data()
    private var clientPairNonce = Data()
    private var pendingHost: SavedHost?
    private var acceptedLocally = false
    private var acceptedRemotely = false
    private var cameraCipher: SessionCipher?
    private var camera: CameraStreamer?
    private var audioKey: SymmetricKey?
    private var audio: AudioReceiver?
    private var micSender: MicSender?
    private var mic: MicStreamer?
    private var isClipboardEnabled = false
    private var clipboardAssembler = ClipboardAssembler()
    private var clipboardTransfer: ClipboardTransfer?
    private var clipboardTimer: DispatchSourceTimer?
    private var nextClipboardTransferID: UInt32 = 1
    private var isClipboardChunkInFlight = false

    private var clipboardChunkInterval: DispatchTimeInterval {
        HostAddress(endpoint: endpoint)?.isTailscale == true ? ClipboardConstants.tailscaleChunkInterval : ClipboardConstants.localChunkInterval
    }

    init(
        endpoint: NWEndpoint,
        mode: HostConnectionMode,
        identity: ClientIdentity,
        display: ClientDisplay,
        pipeline: VideoPipeline,
        clock: SharedClock,
        onEvent: @escaping (HostConnection, HostConnectionEvent) -> Void
    ) {
        self.endpoint = endpoint
        self.mode = mode
        self.identity = identity
        self.display = display
        helloDisplay = display
        self.pipeline = pipeline
        self.clock = clock
        self.onEvent = onEvent
    }

    func start() {
        queue.async { self.begin() }
    }

    func confirmPairing(_ accepted: Bool) {
        queue.async { self.sendPairConfirm(accepted) }
    }

    func requestKeyframe() {
        queue.async {
            guard self.phase == .established else { return }
            self.send(.keyframeRequest)
        }
    }

    func sendLossReport(received: UInt32, lost: UInt32) {
        queue.async {
            guard self.phase == .established else { return }
            self.send(.lossReport(received: received, lost: lost))
        }
    }

    func sendInput(_ event: InputEvent) {
        queue.async {
            guard self.phase == .established else { return }
            self.send(.input(event))
        }
    }

    func sendInputs(_ events: [InputEvent]) {
        queue.async {
            guard self.phase == .established, let connection = self.connection else { return }
            let payload = events.compactMap { self.framed(.input($0)) }.reduce(into: Data()) { $0.append($1) }
            guard !payload.isEmpty else { return }
            connection.send(content: payload, completion: .contentProcessed { [weak self] error in
                guard error != nil else { return }
                self?.connectionLost()
            })
        }
    }

    func sendNack(frameID: UInt32, fragments: [UInt16]) {
        queue.async {
            guard self.phase == .established else { return }
            self.send(.nack(frameID: frameID, fragments: fragments))
        }
    }

    func sendKey(usage: UInt16, isDown: Bool) {
        queue.async {
            guard self.phase == .established else { return }
            self.send(.key(usage: usage, isDown: isDown))
        }
    }

    func sendText(_ text: String) {
        queue.async {
            guard self.phase == .established else { return }
            self.send(.text(text))
        }
    }

    func setCameraEnabled(_ enabled: Bool) {
        queue.async {
            guard self.phase == .established else { return }
            guard enabled else {
                self.cameraIntent.disable(isRunning: self.camera != nil)
                self.stopCamera()
                self.reportCamera(.off)
                return
            }
            let generation = self.cameraIntent.enable()
            CameraAccess.request { granted in
                self.queue.async {
                    guard self.phase == .established, self.cameraIntent.isCurrent(generation) else { return }
                    guard granted else {
                        self.reportCamera(.denied)
                        return
                    }
                    self.send(.cameraStatus(.requested))
                }
            }
        }
    }

    func setCameraLens(_ lens: CameraLens) {
        queue.async {
            self.cameraLens = lens
            guard let camera = self.camera else { return }
            camera.switchLens(to: lens) { active in
                self.queue.async {
                    guard self.camera === camera else { return }
                    EventLog.write("camera lens \(active.rawValue)")
                    self.emit(.cameraLens(active))
                }
            }
        }
    }

    func setMicEnabled(_ enabled: Bool) {
        queue.async {
            guard self.phase == .established else { return }
            guard enabled else {
                self.micIntent.disable(isRunning: self.mic != nil)
                self.stopMic()
                self.reportMic(.off)
                return
            }
            let generation = self.micIntent.enable()
            MicAccess.request { granted in
                self.queue.async {
                    guard self.phase == .established, self.micIntent.isCurrent(generation) else { return }
                    guard granted else {
                        self.reportMic(.denied)
                        return
                    }
                    self.send(.micStatus(.requested))
                }
            }
        }
    }

    func setAudioEnabled(_ enabled: Bool) {
        queue.async {
            self.wantsAudio = enabled
            guard self.phase == .established else { return }
            self.applyAudio()
        }
    }

    func sendClipboard(_ item: ClipboardItem) {
        queue.async {
            guard self.phase == .established, self.isClipboardEnabled else { return }
            self.startClipboardTransfer(item)
        }
    }

    func requestDisplay(_ requested: ClientDisplay) {
        queue.async {
            guard self.phase != .closed else { return }
            guard let request = self.displayTracker.want(requested, now: .now), self.phase == .established else { return }
            self.sendDisplayChange(request)
        }
    }

    func sendHostRequest(_ message: ControlMessage) {
        queue.async {
            guard self.phase == .established, self.role == .screen else { return }
            self.send(message)
        }
    }

    func setPhoneTrackpadWanted(_ wanted: Bool) {
        queue.async {
            guard self.phase == .established, self.role == .screen else { return }
            self.send(.trackpadRequest(enabled: wanted))
        }
    }

    func leave(reason: ByeReason = .closing) {
        queue.async {
            guard self.phase != .closed else { return }
            self.close(sending: self.phase == .established ? .bye(reason) : nil)
        }
    }

    private func begin() {
        guard phase == .idle else { return }
        phase = .connecting
        scheduleTimeout(connectTimeout)
        guard case .session = mode, role == .screen else {
            openControl()
            return
        }
        clock.reset()
        let receiver = VideoReceiver(pipeline: pipeline)
        self.receiver = receiver
        receiver.start { [weak self] port in
            self?.queue.async { self?.videoListenerReady(port) }
        }
    }

    private func videoListenerReady(_ port: UInt16?) {
        guard phase == .connecting else { return }
        guard let port else {
            fail(.videoUnavailable)
            return
        }
        videoPort = port
        openControl()
    }

    private func openControl() {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.serviceClass = .responsiveData
        let connection = NWConnection(to: endpoint, using: parameters)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in self?.connectionStateChanged(state) }
        connection.start(queue: queue)
        receive(on: connection)
    }

    private func receive(on connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: NetworkConstants.controlReceiveChunk) { [weak self] data, _, isComplete, error in
            guard let self, self.connection === connection else { return }
            if let data, !data.isEmpty { self.consume(data) }
            guard !isComplete, error == nil else {
                self.connectionLost()
                return
            }
            guard self.phase != .closed else { return }
            self.receive(on: connection)
        }
    }

    private func connectionStateChanged(_ state: NWConnection.State) {
        switch state {
        case .ready: controlReady()
        case .waiting, .failed:
            EventLog.write("control connection \(state) in phase \(phase)")
            connectionLost()
        default: break
        }
    }

    private func connectionLost() {
        switch phase {
        case .closed: return
        case .idle, .connecting: fail(.unreachable)
        default: fail(.dropped)
        }
    }

    private func controlReady() {
        guard phase == .connecting else { return }
        switch mode {
        case .pairing:
            sendPairRequest()
        case .session:
            guard case let .hostPort(host, _) = connection?.currentPath?.remoteEndpoint else {
                fail(.videoUnavailable)
                return
            }
            receiver?.acceptFlows(from: host)
            sendHello()
        }
    }

    private func sendPairRequest() {
        clientPairNonce = Pairing.makeNonce()
        let clientPublic = identity.privateKey.publicKey
        let commitment = PairingCommitment.make(clientPublic: clientPublic, clientPairNonce: clientPairNonce)
        phase = .awaitingPairResponse
        send(.pairRequest(
            deviceID: identity.deviceID,
            deviceName: identity.deviceName,
            publicKey: clientPublic.rawRepresentation,
            commitment: commitment
        ))
    }

    private func sendHello() {
        clientNonce = SessionKeys.makeNonce()
        helloDisplay = displayTracker.desired ?? display
        phase = .awaitingHelloAck
        scheduleTimeout(NetworkConstants.connectTimeout)
        send(.hello(
            protocolVersion: SidePaneConstants.protocolVersion,
            deviceID: identity.deviceID,
            deviceName: identity.deviceName,
            clientNonce: clientNonce,
            videoPort: videoPort,
            display: helloDisplay,
            isAutomatic: isAutomatic,
            role: role,
            video: helloDisplay.preferredVideoSize(panel: DevicePanel.landscapePixels)
        ))
    }

    private func consume(_ data: Data) {
        let frames: [Data]
        do {
            frames = try deframer.append(data)
        } catch {
            fail(.protocolError)
            return
        }
        for frame in frames {
            guard phase != .closed else { return }
            guard let message = decode(frame) else {
                guard pendingStream == nil else {
                    EventLog.write("first sealed message from host failed to open")
                    fail(.notRecognized)
                    return
                }
                fail(phase == .established ? .dropped : .protocolError)
                return
            }
            if phase == .established, let pending = pendingStream {
                pendingStream = nil
                emit(role == .trackpad ? .trackpadReady(pending.host) : .streaming(pending.host, pending.address, displaySize: pending.displaySize))
            }
            handle(message)
        }
    }

    private func decode(_ frame: Data) -> ControlMessage? {
        guard opener != nil else { return try? ControlMessage(decoding: frame) }
        guard let plaintext = try? opener?.open(frame) else { return nil }
        return try? ControlMessage(decoding: plaintext)
    }

    private func handle(_ message: ControlMessage) {
        switch (phase, message) {
        case let (.awaitingPairResponse, .pairResponse(hostName, publicKey, hostPairNonce)):
            pairResponseReceived(hostName: hostName, publicKey: publicKey, hostPairNonce: hostPairNonce)
        case let (.confirmingCode, .pairConfirm(accepted)):
            remoteConfirmed(accepted)
        case let (.awaitingHelloAck, .helloAck(hostNonce, hostFingerprint, displayWidth, displayHeight, video)):
            helloAckReceived(hostNonce: hostNonce, hostFingerprint: hostFingerprint, displayWidth: displayWidth, displayHeight: displayHeight, video: video)
        case let (.established, .pong(clientTime, hostTime)):
            let now = DispatchTime.now().uptimeNanoseconds
            clock.record(t0: clientTime, t1: hostTime, t2: now)
            lastPongAt = now
        case let (.established, .cameraOn(videoPort)):
            cameraOnReceived(videoPort: videoPort)
        case (.established, .cameraOff):
            cameraIntent.hostTurnedOff()
            guard camera != nil else { return }
            stopCamera()
            emit(.camera(.off))
        case (.established, .cameraKeyframeRequest):
            camera?.requestKeyframe()
        case let (.established, .micOn(port)):
            micOnReceived(port: port)
        case let (.established, .micOff(reason)):
            EventLog.write("mic off from Mac: \(reason)")
            micIntent.hostTurnedOff()
            stopMic()
            emit(.micOff(reason))
        case let (.established, .audioRequest(enabled)):
            wantsAudio = enabled
            emit(.audioChoice(enabled))
            applyAudio()
        case (.established, .audioUnavailable):
            guard audio != nil else { return }
            stopAudio()
            emit(.audio(isOn: false, notice: "Não deu para capturar o som do Mac."))
        case let (.established, .clipboardSync(enabled)):
            clipboardSyncReceived(enabled)
        case let (.established, .clipboardOffer(transferID, kind, totalLength)):
            guard isClipboardEnabled else { return }
            clipboardAssembler.offer(transferID: transferID, kind: kind, totalLength: totalLength)
        case let (.established, .clipboardChunk(transferID, offset, data)):
            clipboardChunkReceived(transferID: transferID, offset: offset, data: data)
        case let (.established, .displayChanged(sequence, displayWidth, displayHeight, video)):
            displayChangedReceived(sequence: sequence, width: displayWidth, height: displayHeight, video: video)
        case let (.established, .hostDetails(modelName, tailscaleName, artwork)):
            guard case let .session(host) = mode else { return }
            emit(.hostDetails(fingerprint: host.fingerprint, modelName: modelName, tailscaleName: tailscaleName, artwork: artwork))
        case let (.established, .trackpadStatus(connected)):
            emit(.trackpadStatus(connected: connected))
        case let (.established, .hostAppearance(isDark)):
            emit(.hostAppearance(isDark: isDark))
        case let (.established, .hostStats(stats)):
            emit(.hostStats(stats))
        case let (.established, .hostSettings(settings)):
            emit(.hostSettings(settings))
        case let (.established, .appUsage(apps)):
            emit(.appUsage(apps))
        case let (.established, .appIcon(pid, icon)):
            emit(.appIcon(pid: pid, icon: icon))
        case let (.established, .mediaUsage(usage)):
            emit(.mediaUsage(usage))
        case let (.established, .secretTextResult(result)):
            emit(.secretTextResult(result))
        case let (_, .bye(reason, deviceName)):
            byeReceived(reason, deviceName: deviceName)
        default:
            break
        }
    }

    private func pairResponseReceived(hostName: String, publicKey: Data, hostPairNonce: Data) {
        do {
            let hostPublic = try Pairing.publicKey(from: publicKey)
            let clientPublic = identity.privateKey.publicKey
            let pairingKey = try PairingSecret.derive(
                localPrivate: identity.privateKey,
                peerPublic: hostPublic,
                hostPublic: hostPublic,
                clientPublic: clientPublic
            )
            let code = try PairingCode.make(
                hostPublic: hostPublic,
                clientPublic: clientPublic,
                hostPairNonce: hostPairNonce,
                clientPairNonce: clientPairNonce,
                pairingKey: pairingKey
            )
            pendingHost = SavedHost(
                name: hostName,
                publicKey: publicKey,
                fingerprint: HostFingerprint.make(publicKey: publicKey),
                pairingKey: pairingKey.withUnsafeBytes { Data($0) }
            )
            send(.pairReveal(clientPairNonce: clientPairNonce))
            phase = .confirmingCode
            scheduleTimeout(NetworkConstants.pairingTimeout)
            emit(.pairingCode(code: code, hostName: hostName))
        } catch {
            fail(.pairingFailed)
        }
    }

    private func sendPairConfirm(_ accepted: Bool) {
        guard phase == .confirmingCode, !acceptedLocally else { return }
        guard accepted else {
            close(sending: .pairConfirm(accepted: false))
            return
        }
        acceptedLocally = true
        guard acceptedRemotely else {
            send(.pairConfirm(accepted: true))
            return
        }
        completePairing(sending: .pairConfirm(accepted: true))
    }

    private func remoteConfirmed(_ accepted: Bool) {
        guard accepted else {
            fail(.pairingRejected)
            return
        }
        acceptedRemotely = true
        guard acceptedLocally else { return }
        completePairing(sending: nil)
    }

    private func completePairing(sending farewell: ControlMessage?) {
        guard let pendingHost else { return }
        let address = HostAddress(endpoint: connection?.currentPath?.remoteEndpoint)
        close(sending: farewell)
        emit(.paired(pendingHost, address))
    }

    private func helloAckReceived(hostNonce: Data, hostFingerprint: String, displayWidth: UInt16, displayHeight: UInt16, video: VideoSize) {
        let displaySize = CGSize(width: Int(displayWidth), height: Int(displayHeight))
        guard case let .session(expected) = mode else { return }
        guard let host = expected.fingerprint == hostFingerprint ? expected : knownHosts.first(where: { $0.fingerprint == hostFingerprint }) else {
            EventLog.write("host \(hostFingerprint) is not paired with this \(identity.deviceName)")
            fail(.notRecognized)
            return
        }
        mode = .session(host)
        guard role == .screen else {
            trackpadAckReceived(host: host, hostNonce: hostNonce)
            return
        }
        do {
            let keys = try SessionKeys.derive(
                pairingKey: SymmetricKey(data: host.pairingKey),
                hostNonce: hostNonce,
                clientNonce: clientNonce
            )
            cipher = SessionCipher(key: keys.clientToHost)
            opener = SessionOpener(key: keys.hostToClient, requiresIncreasingCounter: true)
            cameraCipher = SessionCipher(key: keys.videoClientToHost)
            audioKey = keys.audioHostToClient
            if case let .hostPort(host, _) = connection?.currentPath?.remoteEndpoint {
                micSender = MicSender(host: host, cipher: SessionCipher(key: keys.audioClientToHost))
            }
            pipeline.beginSession(
                id: ObjectIdentifier(self),
                opener: VideoDatagramOpener(opener: SessionOpener(key: keys.videoHostToClient)),
                onKeyframeRequest: { [weak self] in self?.requestKeyframe() },
                onLossReport: { [weak self] received, lost in self?.sendLossReport(received: received, lost: lost) },
                onNack: { [weak self] frameID, fragments in self?.sendNack(frameID: frameID, fragments: fragments) }
            )
        } catch {
            fail(.protocolError)
            return
        }
        phase = .established
        timeout?.cancel()
        timeout = nil
        lastPongAt = DispatchTime.now().uptimeNanoseconds
        sendPing()
        startPingTimer()
        if wantsAudio {
            applyAudio()
        }
        pendingStream = PendingStream(host: host, address: HostAddress(endpoint: connection?.currentPath?.remoteEndpoint), displaySize: displaySize)
        let shown = helloDisplay.resolving(streamWidth: displayWidth, streamHeight: displayHeight)
        EventLog.write("helloAck stream \(displayWidth)x\(displayHeight) video \(video.width)x\(video.height) display \(shown.pixelWidth)x\(shown.pixelHeight)@\(shown.scale)")
        if let request = displayTracker.reset(current: shown, now: .now) {
            sendDisplayChange(request)
        }
    }

    private func trackpadAckReceived(host: SavedHost, hostNonce: Data) {
        do {
            let keys = try SessionKeys.derive(pairingKey: SymmetricKey(data: host.pairingKey), hostNonce: hostNonce, clientNonce: clientNonce)
            cipher = SessionCipher(key: keys.clientToHost)
            opener = SessionOpener(key: keys.hostToClient, requiresIncreasingCounter: true)
        } catch {
            fail(.protocolError)
            return
        }
        phase = .established
        timeout?.cancel()
        timeout = nil
        lastPongAt = DispatchTime.now().uptimeNanoseconds
        pendingStream = PendingStream(host: host, address: HostAddress(endpoint: connection?.currentPath?.remoteEndpoint), displaySize: .zero)
        sendPing()
        startPingTimer()
    }

    private func sendDisplayChange(_ request: DisplayChangeRequest) {
        displayRequestedAt = .now
        EventLog.write("rotation seq=\(request.sequence) requested \(request.display.pixelWidth)x\(request.display.pixelHeight)@\(request.display.scale)")
        send(.displayChange(sequence: request.sequence, display: request.display, video: request.display.preferredVideoSize(panel: DevicePanel.landscapePixels)))
        emit(.displayChangeRequested(sequence: request.sequence))
    }

    private func displayChangedReceived(sequence: UInt16, width: UInt16, height: UInt16, video: VideoSize) {
        let displaySize = CGSize(width: Int(width), height: Int(height))
        let videoSize = video.isUnspecified ? displaySize : CGSize(width: Int(video.width), height: Int(video.height))
        let outcome = displayTracker.received(sequence: sequence, width: width, height: height, now: .now)
        let elapsed = displayRequestedAt.map { ContinuousClock.now - $0 } ?? .zero
        let next: DisplayChangeRequest?
        switch outcome {
        case .stale:
            EventLog.write("rotation seq=\(sequence) stale response ignored")
            return
        case .applied(_, let request):
            EventLog.write("rotation seq=\(sequence) acknowledged \(width)x\(height) video \(video.width)x\(video.height) +\(Int(elapsed / .milliseconds(1)))ms")
            emit(.displayChanged(sequence: sequence, displaySize: displaySize, videoSize: videoSize))
            next = request
        case .refused(_, let request):
            EventLog.write("rotation seq=\(sequence) refused, host kept \(width)x\(height) +\(Int(elapsed / .milliseconds(1)))ms")
            emit(.displayChangeRefused(sequence: sequence, displaySize: displaySize))
            next = request
        }
        displayRequestedAt = nil
        if let next {
            sendDisplayChange(next)
        }
    }

    private func cameraOnReceived(videoPort: UInt16) {
        if let camera {
            guard camera.port != videoPort else {
                send(.cameraStatus(.on))
                return
            }
            stopCamera()
            startCamera(videoPort: videoPort)
            return
        }
        guard cameraIntent.acceptsOn() else {
            send(.cameraStatus(.off))
            return
        }
        let generation = cameraIntent.generation
        CameraAccess.request { granted in
            self.queue.async {
                guard self.phase == .established else { return }
                guard self.cameraIntent.isCurrent(generation) else {
                    self.send(.cameraStatus(.off))
                    return
                }
                guard granted else {
                    self.reportCamera(.denied)
                    return
                }
                self.startCamera(videoPort: videoPort)
            }
        }
    }

    private func startCamera(videoPort: UInt16) {
        guard camera == nil else { return }
        guard let cameraCipher, case let .hostPort(host, _) = connection?.currentPath?.remoteEndpoint else {
            reportCamera(.unavailable)
            return
        }
        let streamer: CameraStreamer
        do {
            streamer = try CameraStreamer(host: host, port: videoPort, cipher: cameraCipher, lens: cameraLens) { [weak self] in
                self?.queue.async { self?.cameraFailed() }
            }
        } catch {
            EventLog.write("camera failed to start: \(error)")
            reportCamera(.unavailable)
            return
        }
        camera = streamer
        emit(.cameraLens(streamer.lens))
        emit(.cameraPreview(streamer.previewSession))
        streamer.start()
        EventLog.write("camera streaming to port \(videoPort)")
        reportCamera(.on)
    }

    private func cameraFailed() {
        guard phase == .established, camera != nil else { return }
        stopCamera()
        reportCamera(.unavailable)
    }

    private func stopCamera() {
        if let camera {
            cameraCipher = camera.stop()
            emit(.cameraPreview(nil))
        }
        camera = nil
    }

    private func reportCamera(_ status: CameraStatus) {
        send(.cameraStatus(status))
        emit(.camera(status))
    }

    private func micOnReceived(port: UInt16) {
        if let mic {
            if mic.port != port {
                do {
                    try mic.retarget(port: port)
                    EventLog.write("mic streaming to port \(port)")
                } catch {
                    EventLog.write("mic failed to change port: \(error)")
                    stopMic()
                    reportMic(.unavailable)
                    return
                }
            }
            reportMic(.on)
            return
        }
        guard micIntent.acceptsOn() else {
            send(.micStatus(.off))
            return
        }
        let generation = micIntent.generation
        MicAccess.request { granted in
            self.queue.async {
                guard self.phase == .established else { return }
                guard self.micIntent.isCurrent(generation) else {
                    self.send(.micStatus(.off))
                    return
                }
                guard granted else {
                    self.reportMic(.denied)
                    return
                }
                self.startMic(port: port)
            }
        }
    }

    private func startMic(port: UInt16) {
        guard mic == nil else {
            reportMic(.on)
            return
        }
        guard let micSender else {
            reportMic(.unavailable)
            return
        }
        do {
            let streamer = try MicStreamer(sender: micSender, clock: clock) { [weak self] in
                self?.queue.async { self?.micFailed() }
            }
            try streamer.start(port: port)
            mic = streamer
        } catch {
            EventLog.write("mic failed to start: \(error)")
            reportMic(.unavailable)
            return
        }
        EventLog.write("mic streaming to port \(port)")
        reportMic(.on)
    }

    private func micFailed() {
        guard phase == .established, mic != nil else { return }
        stopMic()
        reportMic(.unavailable)
    }

    private func stopMic() {
        mic?.stop()
        mic = nil
    }

    private func reportMic(_ status: MicStatus) {
        send(.micStatus(status))
        emit(.mic(status))
    }

    private func applyAudio() {
        guard wantsAudio else {
            let wasOn = audio != nil
            stopAudio()
            send(.audioStatus(enabled: false, port: 0))
            if wasOn {
                emit(.audio(isOn: false, notice: nil))
            }
            return
        }
        guard audio == nil else { return }
        guard let audioKey, case let .hostPort(host, _) = connection?.currentPath?.remoteEndpoint else {
            audioUnavailableOnIPad()
            return
        }
        let receiver = AudioReceiver(audioKey: audioKey, allowedHost: host, clock: clock)
        audio = receiver
        receiver.start { [weak self, weak receiver] port in
            self?.queue.async {
                guard let self, let receiver, self.audio === receiver, self.phase == .established else { return }
                guard let port, port != 0 else {
                    self.audioUnavailableOnIPad()
                    return
                }
                EventLog.write("audio listening on port \(port)")
                self.send(.audioStatus(enabled: true, port: port))
                self.emit(.audio(isOn: true, notice: nil))
            }
        }
    }

    private func audioUnavailableOnIPad() {
        stopAudio()
        send(.audioStatus(enabled: false, port: 0))
        emit(.audio(isOn: false, notice: "Não deu para tocar o som no \(identity.deviceName)."))
    }

    private func stopAudio() {
        audio?.stop()
        audio = nil
    }

    private func clipboardSyncReceived(_ enabled: Bool) {
        isClipboardEnabled = enabled
        if !enabled {
            stopClipboardTransfer()
            clipboardAssembler.reset()
        }
        emit(.clipboardSync(enabled))
    }

    private func clipboardChunkReceived(transferID: UInt32, offset: UInt32, data: Data) {
        guard isClipboardEnabled else { return }
        switch clipboardAssembler.chunk(transferID: transferID, offset: offset, data: data) {
        case let .complete(item):
            emit(.clipboard(item))
        case .discarded:
            EventLog.write("clipboard transfer \(transferID) discarded")
        case .pending, .ignored:
            break
        }
    }

    private func startClipboardTransfer(_ item: ClipboardItem) {
        stopClipboardTransfer()
        var transfer = ClipboardTransfer(item: item, transferID: nextClipboardTransferID)
        nextClipboardTransferID &+= 1
        guard let offer = transfer.next() else { return }
        send(offer)
        clipboardTransfer = transfer
        let interval = clipboardChunkInterval
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + interval, repeating: interval)
        timer.setEventHandler { [weak self] in self?.sendNextClipboardChunk() }
        timer.resume()
        clipboardTimer = timer
    }

    private func sendNextClipboardChunk() {
        guard !isClipboardChunkInFlight else { return }
        guard phase == .established, var transfer = clipboardTransfer, let message = transfer.next() else {
            stopClipboardTransfer()
            return
        }
        clipboardTransfer = transfer
        isClipboardChunkInFlight = true
        let transferID = nextClipboardTransferID
        send(message) { [weak self] in
            guard let self, self.nextClipboardTransferID == transferID else { return }
            self.isClipboardChunkInFlight = false
        }
    }

    private func stopClipboardTransfer() {
        clipboardTimer?.cancel()
        clipboardTimer = nil
        clipboardTransfer = nil
        isClipboardChunkInFlight = false
    }

    private func byeReceived(_ reason: ByeReason, deviceName: String) {
        EventLog.write("bye \(reason) in phase \(phase)")
        switch (phase, reason) {
        case (.awaitingPairResponse, _): fail(.pairingUnavailable)
        case (.confirmingCode, _): fail(.pairingRejected)
        case (_, .displayUnavailable): fail(.displayUnavailable)
        case (_, .unknownDevice): fail(.notRecognized)
        case (_, .unsupportedVersion): fail(.protocolError)
        case (_, .replaced): fail(.replaced)
        case (_, .busy): fail(.busy(deviceName: deviceName))
        case (_, .useAsTrackpad): fail(.useAsTrackpad(deviceName: deviceName))
        case (_, .trackpadEnded): fail(.trackpadEnded)
        default: fail(.dropped)
        }
    }

    private func startPingTimer() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + NetworkConstants.pingInterval, repeating: NetworkConstants.pingInterval)
        timer.setEventHandler { [weak self] in self?.pingTick() }
        timer.resume()
        pingTimer = timer
    }

    private func pingTick() {
        guard phase == .established else { return }
        guard !displayTracker.isOverdue(now: .now) else {
            EventLog.write("rotation seq=\(displayTracker.pending?.sequence ?? 0) unanswered after \(SidePaneConstants.displayChangeTimeout), reconnecting")
            fail(.dropped)
            return
        }
        let now = DispatchTime.now().uptimeNanoseconds
        let isVideoAlive = receiver.map { now &- $0.lastDatagramAt <= NetworkConstants.videoAliveNanoseconds } ?? false
        let limit = isVideoAlive ? max(pongTimeoutNanoseconds, NetworkConstants.weakLinkPongTimeoutNanoseconds) : pongTimeoutNanoseconds
        guard now &- lastPongAt <= limit else {
            EventLog.write("pong timeout after \((DispatchTime.now().uptimeNanoseconds - lastPongAt) / 1_000_000) ms")
            fail(.dropped)
            return
        }
        sendPing()
    }

    private func sendPing() {
        send(.ping(clientTime: DispatchTime.now().uptimeNanoseconds))
    }

    private func scheduleTimeout(_ interval: DispatchTimeInterval) {
        timeout?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.fail(self.phase == .confirmingCode ? .pairingExpired : .unreachable)
        }
        timeout = work
        queue.asyncAfter(deadline: .now() + interval, execute: work)
    }

    private func framed(_ message: ControlMessage) -> Data? {
        let plaintext = message.encoded()
        guard cipher != nil else { return ControlFraming.frame(plaintext) }
        guard let sealed = try? cipher?.seal(plaintext) else { return nil }
        return ControlFraming.frame(sealed)
    }

    private func send(_ message: ControlMessage, onProcessed: (() -> Void)? = nil) {
        guard let connection, let payload = framed(message) else { return }
        let queue = queue
        connection.send(content: payload, completion: .contentProcessed { [weak self] error in
            guard error != nil else {
                if let onProcessed { queue.async(execute: onProcessed) }
                return
            }
            self?.connectionLost()
        })
    }

    private func fail(_ failure: ConnectionFailure) {
        guard phase != .closed else { return }
        close(sending: nil)
        emit(.failed(failure))
    }

    private func close(sending farewell: ControlMessage?) {
        let payload = farewell.flatMap(framed)
        phase = .closed
        timeout?.cancel()
        timeout = nil
        pingTimer?.cancel()
        pingTimer = nil
        stopCamera()
        stopMic()
        micSender = nil
        stopAudio()
        stopClipboardTransfer()
        receiver?.stop()
        receiver = nil
        pipeline.endSession(id: ObjectIdentifier(self))
        guard let connection else { return }
        self.connection = nil
        connection.stateUpdateHandler = nil
        guard let payload else {
            connection.cancel()
            return
        }
        connection.send(content: payload, completion: .contentProcessed { _ in connection.cancel() })
    }

    private func emit(_ event: HostConnectionEvent) {
        DispatchQueue.main.async { self.onEvent(self, event) }
    }
}
