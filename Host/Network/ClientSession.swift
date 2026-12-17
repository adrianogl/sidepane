import CryptoKit
import Foundation
import Network
import SidePaneKit

final class ClientSession {
    private unowned let server: HostServer
    private let connection: NWConnection
    private var deframer = ControlDeframer()
    private var phase = ClientSessionPhase.awaitingFirstMessage
    private var outgoingCipher: SessionCipher?
    private var incomingOpener: SessionOpener?
    private var videoSender: VideoSender?
    private var cameraOpener: SessionOpener?
    private var cameraReceiver: CameraReceiver?
    private var audioKey: SymmetricKey?
    private var audioStreamer: AudioStreamer?
    private var audioPort: UInt16 = 0
    private var micKey: SymmetricKey?
    private var micReceiver: MicReceiver?
    private var micPlayer: MicPlayer?
    private var micPort: UInt16 = 0
    private var isMicStarting = false
    private var lastKeyframeRequest: DispatchTime?
    private var isKeyframeRequestDeferred = false
    private var isClosed = false
    private var deadlineTimer: DispatchSourceTimer?
    private var lastSealedAt: UInt64 = 0
    private var idleTimeoutNanoseconds = NetworkConstants.idleTimeoutNanoseconds
    private var profile: BitrateProfile?
    private var lossHysteresis = LossHysteresis()
    private var congestion = CongestionMonitor()
    private var quality = QualityLadder()
    private var lastEncoderSkips = 0
    private var linkKind = LinkKind.lan
    private var isLinkWeak = false
    private var lastStallAt: UInt64 = 0
    private var streamingStartedAt: UInt64 = 0
    private var sentWirelessState: MacWirelessState?
    private var listedAppPIDs: Set<Int32> = []
    private var sentIconPIDs: Set<Int32> = []
    private var sentMediaUsage: MacMediaUsage?
    private var isSamplingMediaUsage = false
    private let resources = MacResourceSampler()

    private var activeProfile: BitrateProfile? {
        isLinkWeak ? profile?.weakLink : profile
    }

    private var currentIdleTimeoutNanoseconds: UInt64 {
        isLinkWeak ? NetworkConstants.weakLinkIdleTimeoutNanoseconds : idleTimeoutNanoseconds
    }

    private var detectsWeakLink: Bool {
        profile != nil && linkKind == .lan
    }
    private var isClipboardEnabled = false
    private var clipboardAssembler = ClipboardAssembler()
    private var clipboardTransfer: ClipboardTransfer?
    private var clipboardTimer: DispatchSourceTimer?
    private var nextClipboardTransferID: UInt32 = 1
    private var isClipboardChunkInFlight = false
    private var clipboardChunkInterval = ClipboardConstants.localChunkInterval
    private(set) var deviceName = ""
    private(set) var deviceID: UUID?
    private(set) var receivedBye: ByeReason?
    private var isAutomatic = false
    private var role = SessionRole.screen

    var isAwaitingHandshake: Bool {
        switch phase {
        case .streaming, .finished: false
        default: true
        }
    }

    init(connection: NWConnection, server: HostServer) {
        self.connection = connection
        self.server = server
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .failed, .cancelled:
                self.abort()
            default:
                break
            }
        }
        let timer = DispatchSource.makeTimerSource(queue: server.queue)
        timer.setEventHandler { [weak self] in self?.deadlineReached() }
        timer.schedule(deadline: .now() + NetworkConstants.handshakeTimeout)
        timer.resume()
        deadlineTimer = timer
        connection.start(queue: server.queue)
        receive()
    }

    func hostConfirmedPairing(_ accepted: Bool) {
        guard case .awaitingPairConfirm(var decision) = phase else { return }
        send(.pairConfirm(accepted: accepted))
        guard accepted else {
            server.pairingEnded(self, paired: false)
            close(bye: nil)
            return
        }
        decision.hostAccepted = true
        completePairingIfReady(decision)
    }

    func cancelPairing() {
        switch phase {
        case .awaitingPairConfirm:
            hostConfirmedPairing(false)
        case .awaitingReveal:
            server.pairingEnded(self, paired: false)
            close(bye: .closing)
        default:
            break
        }
    }

    func close(bye reason: ByeReason?, deviceName busyDeviceName: String = "") {
        guard !isClosed else { return }
        markClosed()
        if let reason {
            send(.bye(reason, deviceName: busyDeviceName))
        }
        let connection = connection
        connection.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    func abort() {
        guard !isClosed else { return }
        markClosed()
        connection.cancel()
    }

    private func markClosed() {
        isClosed = true
        phase = .finished
        deadlineTimer?.cancel()
        deadlineTimer = nil
        videoSender?.stop()
        videoSender = nil
        tearDownCamera()
        tearDownMic()
        stopAudio()
        stopClipboardTransfer()
        server.sessionClosed(self)
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: NetworkConstants.receiveChunkSize) { [weak self] data, _, isComplete, error in
            guard let self, !self.isClosed else { return }
            if let data, !data.isEmpty {
                self.ingest(data)
            }
            guard !self.isClosed else { return }
            guard !isComplete, error == nil else {
                self.abort()
                return
            }
            self.receive()
        }
    }

    private func ingest(_ data: Data) {
        let frames: [Data]
        do {
            frames = try deframer.append(data)
        } catch {
            abort()
            return
        }
        for frame in frames {
            guard !isClosed else { return }
            handle(frame)
        }
    }

    private func handle(_ payload: Data) {
        guard var opener = incomingOpener else {
            guard let message = try? ControlMessage(decoding: payload) else {
                close(bye: .closing)
                return
            }
            handlePlaintext(message)
            return
        }
        guard let plaintext = try? opener.open(payload), let message = try? ControlMessage(decoding: plaintext) else {
            NSLog("SidePane: control message failed to open, closing session")
            abort()
            return
        }
        incomingOpener = opener
        lastSealedAt = DispatchTime.now().uptimeNanoseconds
        if isLinkWeak, lastSealedAt &- lastStallAt >= NetworkConstants.weakLinkRecoveryNanoseconds {
            setLinkWeak(false, reason: "client steady for \(NetworkConstants.weakLinkRecoveryNanoseconds / 1_000_000_000) s")
        }
        handleSealed(message)
    }

    private func handlePlaintext(_ message: ControlMessage) {
        switch (phase, message) {
        case let (.awaitingFirstMessage, .pairRequest(deviceID, deviceName, publicKey, commitment)):
            beginPairing(deviceID: deviceID, deviceName: deviceName, publicKey: publicKey, commitment: commitment)
        case let (.awaitingFirstMessage, .hello(protocolVersion, deviceID, deviceName, clientNonce, videoPort, display, isAutomatic, role, video)):
            self.isAutomatic = isAutomatic
            self.role = role
            beginSession(
                protocolVersion: protocolVersion,
                deviceID: deviceID,
                deviceName: deviceName,
                clientNonce: clientNonce,
                videoPort: videoPort,
                display: display,
                video: video
            )
        case let (.awaitingReveal(handshake), .pairReveal(clientPairNonce)):
            reveal(handshake, clientPairNonce: clientPairNonce)
        case let (.awaitingPairConfirm(decision), .pairConfirm(accepted)):
            clientConfirmedPairing(decision, accepted: accepted)
        case (.awaitingPairConfirm, .bye), (.awaitingReveal, .bye):
            server.pairingEnded(self, paired: false)
            close(bye: nil)
        case let (_, .bye(reason, _)):
            receivedBye = reason
            close(bye: nil)
        default:
            close(bye: .closing)
        }
    }

    private func handleSealed(_ message: ControlMessage) {
        if case let .awaitingFirstSealed(handshake) = phase {
            authenticate(handshake)
            guard !isClosed else { return }
        }
        switch message {
        case let .ping(clientTime):
            send(.pong(clientTime: clientTime, hostTime: DispatchTime.now().uptimeNanoseconds))
        case .keyframeRequest:
            handleKeyframeRequest()
        case let .input(event):
            server.injectInput(event, from: self)
        case let .key(usage, isDown):
            server.injectKey(usage: usage, isDown: isDown, from: self)
        case let .text(text):
            server.injectText(text, from: self)
        case let .secretText(text):
            server.typeSecret(text, from: self)
        case let .nack(frameID, fragments):
            videoSender?.retransmit(frameID: frameID, fragments: fragments)
        case let .lossReport(received, lost):
            handleLossReport(received: received, lost: lost)
        case let .cameraStatus(status):
            handleCameraStatus(status)
        case let .audioStatus(enabled, port):
            handleAudioStatus(enabled: enabled, port: port)
        case let .micStatus(status):
            handleMicStatus(status)
        case let .clipboardOffer(transferID, kind, totalLength):
            guard isClipboardEnabled else { return }
            clipboardAssembler.offer(transferID: transferID, kind: kind, totalLength: totalLength)
        case let .clipboardChunk(transferID, offset, data):
            handleClipboardChunk(transferID: transferID, offset: offset, data: data)
        case let .trackpadRequest(enabled):
            server.setPhoneTrackpadWanted(enabled, from: self)
        case let .displayChange(sequence, display, video):
            guard case .streaming = phase else { return }
            server.requestDisplayChange(DisplayChangeRequest(sequence: sequence, display: display, video: video), from: self)
        case let .changeHostSetting(change):
            server.changeSetting(change, from: self)
        case let .openMacSettings(pane):
            server.openMacSettings(pane, from: self)
        case .appUsageRequest:
            requestAppUsage()
        case let .quitApp(pid):
            guard role == .screen, listedAppPIDs.contains(pid) else { return }
            server.appUsage.quit(pid: pid)
        case .forgetOtherDevices:
            server.forgetOtherDevices(from: self)
        case .useMicAsMacDefault:
            useMicAsMacDefault()
        case let .bye(reason, _):
            receivedBye = reason
            close(bye: nil)
        default:
            abort()
        }
    }

    private func beginPairing(deviceID: UUID, deviceName: String, publicKey: Data, commitment: Data) {
        guard server.claimPairing(self) else {
            NSLog("SidePane: pairing refused, window closed or busy")
            close(bye: .closing)
            return
        }
        guard let clientPublic = try? Pairing.publicKey(from: publicKey) else {
            server.pairingEnded(self, paired: false)
            close(bye: .closing)
            return
        }
        self.deviceName = deviceName
        let hostPairNonce = Pairing.makeNonce()
        phase = .awaitingReveal(PairingHandshake(
            deviceID: deviceID,
            deviceName: deviceName,
            clientPublic: clientPublic,
            commitment: commitment,
            hostPairNonce: hostPairNonce
        ))
        send(.pairResponse(hostName: server.hostName, publicKey: server.identity.publicKeyData, hostPairNonce: hostPairNonce))
    }

    private func reveal(_ handshake: PairingHandshake, clientPairNonce: Data) {
        let identity = server.identity
        guard PairingCommitment.matches(handshake.commitment, clientPublic: handshake.clientPublic, clientPairNonce: clientPairNonce),
              let pairingKey = try? PairingSecret.derive(
                  localPrivate: identity.privateKey,
                  peerPublic: handshake.clientPublic,
                  hostPublic: identity.publicKey,
                  clientPublic: handshake.clientPublic
              ),
              let code = try? PairingCode.make(
                  hostPublic: identity.publicKey,
                  clientPublic: handshake.clientPublic,
                  hostPairNonce: handshake.hostPairNonce,
                  clientPairNonce: clientPairNonce,
                  pairingKey: pairingKey
              )
        else {
            NSLog("SidePane: pairing commitment mismatch")
            server.pairingEnded(self, paired: false)
            close(bye: .closing)
            return
        }
        phase = .awaitingPairConfirm(PairingDecision(deviceID: handshake.deviceID, deviceName: handshake.deviceName, pairingKey: pairingKey))
        deadlineTimer?.schedule(deadline: .now() + NetworkConstants.pairingConfirmTimeout)
        server.pairingCodeReady(self, code: code, deviceName: handshake.deviceName)
    }

    private func clientConfirmedPairing(_ decision: PairingDecision, accepted: Bool) {
        guard accepted else {
            server.pairingEnded(self, paired: false)
            close(bye: nil)
            return
        }
        var decision = decision
        decision.clientAccepted = true
        completePairingIfReady(decision)
    }

    private func completePairingIfReady(_ decision: PairingDecision) {
        guard decision.isComplete else {
            phase = .awaitingPairConfirm(decision)
            return
        }
        let device = PairedDevice(name: decision.deviceName, pairingKey: decision.pairingKey.withUnsafeBytes { Data($0) })
        let saved = server.devices.save(device, for: decision.deviceID)
        NSLog("SidePane: pairing finished saved=%d", saved ? 1 : 0)
        server.pairingEnded(self, paired: saved)
        close(bye: saved ? nil : .closing)
    }

    func displayChanged() {
        guard !isClosed, case let .awaitingDisplay(request) = phase else { return }
        finishHello(request)
    }

    private func beginSession(
        protocolVersion: UInt16,
        deviceID: UUID,
        deviceName: String,
        clientNonce: Data,
        videoPort: UInt16,
        display: ClientDisplay,
        video: VideoSize
    ) {
        guard protocolVersion == SidePaneConstants.protocolVersion else {
            NSLog("SidePane: hello refused, protocol version %d", protocolVersion)
            close(bye: .unsupportedVersion)
            return
        }
        guard let device = server.devices.device(for: deviceID) else {
            NSLog("SidePane: hello refused, unknown device %@", deviceID.uuidString)
            close(bye: .unknownDevice)
            return
        }
        guard !refusesAsBusy(deviceID: deviceID, deviceName: deviceName) else { return }
        guard role == .screen else {
            self.deviceName = deviceName
            self.deviceID = deviceID
            finishHello(SessionRequest(deviceName: deviceName, pairingKey: device.symmetricKey, clientNonce: clientNonce, videoPort: 0, display: display, video: video))
            return
        }
        guard server.display != nil || server.isDisplayParked, videoPort != 0 else {
            NSLog("SidePane: hello refused, no video source")
            close(bye: .displayUnavailable)
            return
        }
        self.deviceName = deviceName
        self.deviceID = deviceID
        let request = SessionRequest(
            deviceName: deviceName,
            pairingKey: device.symmetricKey,
            clientNonce: clientNonce,
            videoPort: videoPort,
            display: display,
            video: video
        )
        guard server.display == display, server.pipeline?.videoSize == display.videoSize(requested: video) else {
            phase = .awaitingDisplay(request)
            server.requestDisplay(display, video: video, deviceID: deviceID)
            return
        }
        finishHello(request)
    }

    private func finishHello(_ request: SessionRequest) {
        guard let display = server.display ?? (role == .trackpad ? request.display : nil) else {
            NSLog("SidePane: hello refused, no video source")
            close(bye: .displayUnavailable)
            return
        }
        let hostNonce = SessionKeys.makeNonce()
        guard let keys = try? SessionKeys.derive(pairingKey: request.pairingKey, hostNonce: hostNonce, clientNonce: request.clientNonce) else {
            close(bye: .closing)
            return
        }
        let video = role == .trackpad ? display.streamSize : server.pipeline?.videoSize ?? display.streamSize
        NSLog("SidePane: helloAck display=%dx%d video=%dx%d", display.streamWidth, display.streamHeight, video.width, video.height)
        send(.helloAck(
            hostNonce: hostNonce,
            hostFingerprint: server.identity.fingerprint,
            displayWidth: display.streamWidth,
            displayHeight: display.streamHeight,
            video: video
        ))
        outgoingCipher = SessionCipher(key: keys.hostToClient)
        incomingOpener = SessionOpener(key: keys.clientToHost, requiresIncreasingCounter: true)
        phase = .awaitingFirstSealed(SessionHandshake(deviceName: request.deviceName, display: request.display, videoPort: request.videoPort, videoKey: keys.videoHostToClient, cameraKey: keys.videoClientToHost, audioKey: keys.audioHostToClient, micKey: keys.audioClientToHost))
    }

    private func refusesAsBusy(deviceID: UUID?, deviceName: String) -> Bool {
        guard role == .screen, let deviceID, let busyDeviceName = server.activeDeviceName(other: deviceID) else { return false }
        let wantedAsTrackpad = server.wantsPhoneTrackpad && deviceName == NetworkConstants.phoneDeviceName
        guard isAutomatic || wantedAsTrackpad else { return false }
        let reason: ByeReason = wantedAsTrackpad ? .useAsTrackpad : .busy
        NSLog("SidePane: hello refused, busy with device=%@ reason=%d", busyDeviceName, reason.rawValue)
        close(bye: reason, deviceName: busyDeviceName)
        return true
    }

    private func authenticate(_ handshake: SessionHandshake) {
        guard !refusesAsBusy(deviceID: deviceID, deviceName: handshake.deviceName) else { return }
        guard role == .screen else {
            phase = .streaming
            deadlineTimer?.schedule(deadline: .now() + NetworkConstants.idleTimeout)
            NSLog("SidePane: trackpad session authenticated device=%@", handshake.deviceName)
            server.trackpadAuthenticated(self)
            return
        }
        guard case let .hostPort(host, _) = connection.endpoint,
              let port = NWEndpoint.Port(rawValue: handshake.videoPort)
        else {
            close(bye: .closing)
            return
        }
        guard let pipeline = server.pipeline else {
            close(bye: server.isDisplayParked ? .closing : .displayUnavailable)
            return
        }
        let queue = server.queue
        let sender = VideoSender(
            host: host,
            port: port,
            controlPath: connection.currentPath,
            videoKey: handshake.videoKey,
            requestKeyframe: { [weak server = self.server] in queue.async { server?.pipeline?.requestKeyframe() } },
            onFailure: { [weak self] in queue.async { self?.videoFailed() } },
            onFrameRate: { [weak self] framesPerSecond in
                queue.async {
                    guard let self else { return }
                    self.server.reportFrameRate(framesPerSecond, from: self)
                }
            },
            onRetransmitStats: { [weak self] sent, retransmitted in
                queue.async { self?.handleRetransmitStats(sent: sent, retransmitted: retransmitted) }
            },
            onPeriodStats: { [weak self] stats in
                queue.async { self?.sendHostStats(stats) }
            }
        )
        let linkKind = LinkClassifier.kind(forHost: "\(host)")
        self.linkKind = linkKind
        streamingStartedAt = DispatchTime.now().uptimeNanoseconds
        idleTimeoutNanoseconds = linkKind == .tailscale ? NetworkConstants.tailscaleIdleTimeoutNanoseconds : NetworkConstants.idleTimeoutNanoseconds
        clipboardChunkInterval = linkKind == .tailscale ? ClipboardConstants.tailscaleChunkInterval : ClipboardConstants.localChunkInterval
        let profile = BitrateProfile(kind: linkKind)
        pipeline.apply(profile: profile, mode: server.qualityMode)
        self.profile = profile
        lastEncoderSkips = pipeline.encoderSkippedFrames
        sender.start()
        if UserDefaults.standard.bool(forKey: NetworkConstants.networkProbeArgument) {
            sender.startProbe()
        }
        videoSender = sender
        cameraOpener = SessionOpener(key: handshake.cameraKey)
        audioKey = handshake.audioKey
        micKey = handshake.micKey
        phase = .streaming
        deadlineTimer?.schedule(deadline: .now() + .nanoseconds(Int(NetworkConstants.idleCheckNanoseconds)))
        NSLog(
            "SidePane: session authenticated device=%@ display=%dx%d@%d video=%@:%d",
            handshake.deviceName, handshake.display.pixelWidth, handshake.display.pixelHeight, handshake.display.scale,
            String(describing: host), handshake.videoPort
        )
        server.sessionAuthenticated(self, sender: sender)
        let details = server.machineDetails
        send(.hostDetails(modelName: details.modelName ?? "", tailscaleName: details.tailscaleName ?? "", artwork: details.artwork))
        NSLog("SidePane: host details sent model=%@ tailscale=%@ artwork=%d bytes", details.modelName ?? "none", details.tailscaleName ?? "none", details.artwork.count)
        isClipboardEnabled = server.isClipboardEnabled
        send(.clipboardSync(enabled: isClipboardEnabled))
        sendHostSettings()
        refreshMediaUsage()
    }

    func sendHostSettings() {
        guard !isClosed, case .streaming = phase, role == .screen else { return }
        let wireless = MacSystemSettings.wirelessState()
        sentWirelessState = wireless
        send(.hostSettings(HostSettings(
            silencesDisplays: server.silencesDisplays,
            sharesClipboard: server.isClipboardEnabled,
            quality: server.qualityMode,
            isAirDropOn: wireless.isAirDropOn,
            isUniversalControlOn: wireless.isUniversalControlOn,
            otherDeviceNames: server.otherDeviceNames(excluding: deviceID)
        )))
    }

    func qualityModeChanged() {
        guard !isClosed, case .streaming = phase, let activeProfile else { return }
        server.pipeline?.apply(profile: activeProfile, quality: quality, mode: server.qualityMode)
        let target = activeProfile.target(at: quality, mode: server.qualityMode)
        NSLog("SidePane: quality mode %d, now %d fps at %d Mbps", server.qualityMode.rawValue, target.frameRate, target.bitRate / 1_000_000)
        sendHostSettings()
    }

    private func requestAppUsage() {
        guard case .streaming = phase, role == .screen else { return }
        let queue = server.queue
        server.appUsage.sample { [weak self] apps, icons in
            queue.async {
                guard let self, !self.isClosed, case .streaming = self.phase else { return }
                self.listedAppPIDs = Set(apps.map(\.pid))
                self.send(.appUsage(apps))
                for (pid, icon) in icons where !self.sentIconPIDs.contains(pid) {
                    self.sentIconPIDs.insert(pid)
                    self.send(.appIcon(pid: pid, icon: icon))
                }
            }
        }
    }

    private func refreshMediaUsage() {
        guard case .streaming = phase, role == .screen, !isSamplingMediaUsage else { return }
        isSamplingMediaUsage = true
        let queue = server.queue
        server.mediaUsage.sample { [weak self] usage in
            queue.async {
                self?.isSamplingMediaUsage = false
                self?.mediaUsageSampled(usage)
            }
        }
    }

    private func useMicAsMacDefault() {
        guard case .streaming = phase, role == .screen else { return }
        let queue = server.queue
        server.mediaUsage.useBlackHoleAsDefaultInput { [weak self] usage in
            queue.async { self?.mediaUsageSampled(usage) }
        }
    }

    private func mediaUsageSampled(_ usage: MacMediaUsage) {
        guard !isClosed, case .streaming = phase, usage != sentMediaUsage else { return }
        sentMediaUsage = usage
        send(.mediaUsage(usage))
    }

    func pipelineReplaced(sequence: UInt16?) {
        guard !isClosed, case .streaming = phase, let pipeline = server.pipeline, let display = server.display else { return }
        if let activeProfile {
            pipeline.apply(profile: activeProfile, quality: quality, mode: server.qualityMode)
        }
        lastEncoderSkips = pipeline.encoderSkippedFrames
        if let sequence {
            sendDisplayChanged(sequence: sequence, display: display, video: pipeline.videoSize)
        }
        pipeline.start()
        pipeline.requestKeyframe()
        if audioPort != 0 {
            audioStreamer?.restartCapture()
        }
    }

    func sendAppearance(isDark: Bool) {
        guard !isClosed, case .streaming = phase, role == .screen else { return }
        send(.hostAppearance(isDark: isDark))
    }

    func sendSecretTextResult(_ result: SecretTextResult) {
        guard !isClosed, case .streaming = phase else { return }
        send(.secretTextResult(result))
    }

    func sendTrackpadStatus(_ connected: Bool) {
        guard !isClosed, case .streaming = phase, role == .screen else { return }
        send(.trackpadStatus(connected: connected))
    }

    func sendDisplayChanged(sequence: UInt16, display: ClientDisplay, video: VideoSize) {
        guard !isClosed, case .streaming = phase else { return }
        NSLog("SidePane: displayChanged seq=%d display=%dx%d video=%dx%d", sequence, display.streamWidth, display.streamHeight, video.width, video.height)
        send(.displayChanged(sequence: sequence, displayWidth: display.streamWidth, displayHeight: display.streamHeight, video: video))
    }

    private func deadlineReached() {
        guard !isClosed else { return }
        guard case .streaming = phase else {
            NSLog("SidePane: handshake timed out, closing session")
            abort()
            return
        }
        let now = DispatchTime.now().uptimeNanoseconds
        let idle = now &- lastSealedAt
        if detectsWeakLink, idle >= NetworkConstants.weakLinkStallNanoseconds {
            lastStallAt = now
            if !isLinkWeak {
                setLinkWeak(true, reason: "client silent for \(idle / 1_000_000) ms")
            }
        }
        let timeout = currentIdleTimeoutNanoseconds
        guard idle >= timeout else {
            let remaining = timeout - idle
            let next = detectsWeakLink ? min(remaining, NetworkConstants.idleCheckNanoseconds) : remaining
            deadlineTimer?.schedule(deadline: .now() + .nanoseconds(Int(next)))
            return
        }
        NSLog("SidePane: client idle for %llu ms, closing session", idle / 1_000_000)
        abort()
    }

    private func videoFailed() {
        guard !isClosed, case .streaming = phase else { return }
        NSLog("SidePane: video connection failed, closing session")
        close(bye: .closing)
    }

    private func handleKeyframeRequest() {
        videoSender?.noteKeyframeRequest()
        guard !isKeyframeRequestDeferred else { return }
        let now = DispatchTime.now()
        guard let lastKeyframeRequest, now < lastKeyframeRequest + NetworkConstants.keyframeRequestMinInterval else {
            forwardKeyframeRequest()
            return
        }
        isKeyframeRequestDeferred = true
        server.queue.asyncAfter(deadline: lastKeyframeRequest + NetworkConstants.keyframeRequestMinInterval) { [weak self] in
            guard let self, !self.isClosed else { return }
            self.isKeyframeRequestDeferred = false
            self.forwardKeyframeRequest()
        }
    }

    private func handleLossReport(received: UInt32, lost: UInt32) {
        guard let lossRatio = LossCounter.lossRatio(received: received, lost: lost) else { return }
        guard DispatchTime.now().uptimeNanoseconds &- streamingStartedAt >= NetworkConstants.lossStartupGraceNanoseconds else {
            NSLog("SidePane: startup loss %.1f%% received=%u lost=%u ignored", lossRatio * 100, received, lost)
            return
        }
        lossHysteresis.record(received: received, lost: lost)
        updateDegradation(isWorsening: lossRatio > ProfileConstants.degradeLossRatio, reason: String(format: "loss %.1f%% received=%u lost=%u", lossRatio * 100, received, lost))
    }

    private func sendHostStats(_ stats: VideoSenderStats) {
        guard !isClosed, case .streaming = phase, role == .screen, let activeProfile else { return }
        let skipped = server.pipeline?.encoderSkippedFrames ?? 0
        let newSkips = skipped >= lastEncoderSkips ? skipped - lastEncoderSkips : skipped
        lastEncoderSkips = skipped
        let seconds = NetworkConstants.statsIntervalSeconds
        let datagrams = stats.datagramsSent + stats.datagramsRetransmitted
        let retransmitPercent = datagrams > 0 ? Double(stats.datagramsRetransmitted) / Double(datagrams) * 100 : 0
        let target = activeProfile.target(at: quality, mode: server.qualityMode)
        send(.hostStats(HostStreamStats(
            framesPerSecond: Float(Double(stats.framesSent) / seconds),
            targetFrameRate: UInt8(clamping: target.frameRate),
            targetBitRate: UInt32(clamping: target.bitRate),
            encodeP50Micros: UInt32(clamping: (stats.encodeDurations.p50 ?? 0) / 1000),
            encodeP95Micros: UInt32(clamping: (stats.encodeDurations.p95 ?? 0) / 1000),
            encoderSkipsPerSecond: Float(Double(newSkips) / seconds),
            retransmitPercent: Float(retransmitPercent),
            sendDropsPerSecond: Float(Double(stats.framesDropped) / seconds),
            macCPUPercent: resources.cpuPercent(),
            memoryUsedBytes: resources.memoryUsedBytes(),
            memoryTotalBytes: resources.memoryTotalBytes,
            memoryPressure: resources.memoryPressure()
        )))
        if MacSystemSettings.wirelessState() != sentWirelessState {
            sendHostSettings()
        }
        refreshMediaUsage()
    }

    private func handleRetransmitStats(sent: Int, retransmitted: Int) {
        guard !isClosed else { return }
        congestion.record(datagramsSent: sent, retransmitted: retransmitted)
        let isWorsening = sent >= NetworkConstants.congestionMinDatagrams
            && Double(retransmitted) / Double(sent) > NetworkConstants.congestionRetransmitRatio
        updateDegradation(isWorsening: isWorsening, reason: "retransmitted \(retransmitted) of \(sent) datagrams")
    }

    private func setLinkWeak(_ weak: Bool, reason: String) {
        isLinkWeak = weak
        guard let activeProfile else { return }
        server.pipeline?.apply(profile: activeProfile, quality: quality, mode: server.qualityMode)
        NSLog("SidePane: weak link %@ (%@), now %d Mbps", weak ? "on" : "off", reason, activeProfile.target(at: quality, mode: server.qualityMode).bitRate / 1_000_000)
    }

    private func updateDegradation(isWorsening: Bool, reason: String) {
        guard let profile = activeProfile else { return }
        let isStressed = lossHysteresis.isDegraded || congestion.isCongested
        guard quality.update(isStressed: isStressed, isWorsening: isWorsening, now: DispatchTime.now().uptimeNanoseconds) else { return }
        server.pipeline?.apply(profile: profile, quality: quality, mode: server.qualityMode)
        let target = profile.target(at: quality, mode: server.qualityMode)
        NSLog("SidePane: %@, now %d fps at %d Mbps", reason, target.frameRate, target.bitRate / 1_000_000)
    }

    func startCamera() {
        guard !isClosed, case .streaming = phase, let cameraOpener, case let .hostPort(host, _) = connection.endpoint else { return }
        guard cameraReceiver == nil else { return }
        let queue = server.queue
        let receiver = CameraReceiver(
            allowedHost: host,
            opener: cameraOpener,
            requestKeyframe: { [weak self] in
                queue.async {
                    guard let self, !self.isClosed, self.cameraReceiver != nil else { return }
                    self.send(.cameraKeyframeRequest)
                }
            }
        )
        cameraReceiver = receiver
        receiver.start { [weak self, weak receiver] port in
            queue.async {
                guard let self, let receiver, self.cameraReceiver === receiver, !self.isClosed else { return }
                guard let port, port != 0 else {
                    NSLog("SidePane: camera listener failed")
                    self.send(.cameraOff)
                    self.tearDownCamera()
                    self.server.cameraChanged(.unavailable, from: self)
                    return
                }
                NSLog("SidePane: camera listening on %d", port)
                self.send(.cameraOn(videoPort: port))
            }
        }
    }

    func stopCamera() {
        guard !isClosed, cameraReceiver != nil else { return }
        send(.cameraOff)
        tearDownCamera()
        server.cameraChanged(.off, from: self)
    }

    private func handleCameraStatus(_ status: CameraStatus) {
        NSLog("SidePane: camera status %@", String(describing: status))
        switch status {
        case .requested:
            startCamera()
        case .on:
            guard cameraReceiver != nil else { return }
            server.cameraChanged(.on, from: self)
        case .off, .denied, .unavailable:
            tearDownCamera()
            server.cameraChanged(status, from: self)
        }
    }

    func startMic() {
        guard !isClosed, case .streaming = phase else { return }
        guard micPort == 0, !isMicStarting else {
            if micPort != 0 {
                send(.micOn(port: micPort))
            }
            return
        }
        guard AudioDevices.device(withUID: MicConstants.blackHoleUID) != nil else {
            NSLog("SidePane: mic refused, BlackHole is not installed")
            send(.micOff(reason: .blackHoleMissing))
            server.micChanged(.blackHoleMissing, from: self)
            return
        }
        guard let receiver = micReceiver ?? makeMicReceiver() else {
            micFailed(.outputFailed, force: true)
            return
        }
        let queue = server.queue
        let player: MicPlayer
        do {
            player = try MicPlayer(playout: receiver.playout) { [weak self] reason in
                queue.async { self?.micFailed(reason) }
            }
            try player.start()
        } catch MicError.blackHoleMissing {
            send(.micOff(reason: .blackHoleMissing))
            server.micChanged(.blackHoleMissing, from: self)
            return
        } catch {
            NSLog("SidePane: mic output failed to start: %@", String(describing: error))
            send(.micOff(reason: .outputFailed))
            server.micChanged(.outputFailed, from: self)
            return
        }
        micPlayer = player
        isMicStarting = true
        receiver.start(
            outputLatency: { [weak player] in player?.outputLatency ?? 0 },
            onReady: { [weak self, weak receiver] port in
                queue.async {
                    guard let self, let receiver, self.micReceiver === receiver, self.isMicStarting, !self.isClosed else { return }
                    self.isMicStarting = false
                    guard let port, port != 0 else {
                        NSLog("SidePane: mic listener failed")
                        self.micFailed(.outputFailed, force: true)
                        return
                    }
                    NSLog("SidePane: mic listening on %d", port)
                    self.micPort = port
                    self.send(.micOn(port: port))
                }
            },
            onFailure: { [weak self, weak receiver] in
                queue.async {
                    guard let self, let receiver, self.micReceiver === receiver, self.micPort != 0 else { return }
                    self.micFailed(.outputFailed)
                }
            }
        )
    }

    func stopMic() {
        guard !isClosed, isMicActive else { return }
        send(.micOff(reason: .stopped))
        tearDownMic()
        server.micChanged(.off, from: self)
    }

    func micFailed(_ reason: MicOffReason) {
        micFailed(reason, force: false)
    }

    private var isMicActive: Bool { micPort != 0 || isMicStarting || micPlayer != nil }

    private func micFailed(_ reason: MicOffReason, force: Bool) {
        guard !isClosed, force || isMicActive else { return }
        NSLog("SidePane: mic failed: %@", String(describing: reason))
        send(.micOff(reason: reason))
        tearDownMic()
        server.micChanged(reason == .blackHoleMissing ? .blackHoleMissing : .outputFailed, from: self)
    }

    private func makeMicReceiver() -> MicReceiver? {
        guard let micKey, case let .hostPort(host, _) = connection.endpoint else { return nil }
        do {
            let receiver = try MicReceiver(micKey: micKey, allowedHost: host)
            micReceiver = receiver
            return receiver
        } catch {
            NSLog("SidePane: mic decoder unavailable: %@", String(describing: error))
            return nil
        }
    }

    private func handleMicStatus(_ status: MicStatus) {
        guard case .streaming = phase else { return }
        NSLog("SidePane: mic status %@", String(describing: status))
        switch status {
        case .requested:
            startMic()
        case .on:
            guard micPort != 0 else { return }
            server.micChanged(.on, from: self)
        case .off:
            tearDownMic()
            server.micChanged(.off, from: self)
        case .denied:
            tearDownMic()
            server.micChanged(.denied, from: self)
        case .unavailable:
            tearDownMic()
            server.micChanged(.unavailable, from: self)
        }
    }

    private func tearDownMic() {
        isMicStarting = false
        micPort = 0
        micReceiver?.stop()
        micPlayer?.stop()
        micPlayer = nil
    }

    func requestAudio(_ enabled: Bool) {
        guard !isClosed, case .streaming = phase else { return }
        send(.audioRequest(enabled: enabled))
    }

    private func handleAudioStatus(enabled: Bool, port: UInt16) {
        guard case .streaming = phase else { return }
        NSLog("SidePane: audio status enabled=%d port=%d", enabled ? 1 : 0, port)
        guard enabled else {
            guard audioPort != 0 else { return }
            stopAudio()
            server.audioChanged(.off, from: self)
            return
        }
        guard let endpointPort = NWEndpoint.Port(rawValue: port), port != 0,
              let streamer = audioStreamer ?? makeAudioStreamer()
        else {
            audioFailed()
            return
        }
        let wasOff = audioPort == 0
        audioPort = port
        streamer.start(port: endpointPort)
        if wasOff {
            server.audioChanged(.on, from: self)
        }
    }

    private func makeAudioStreamer() -> AudioStreamer? {
        guard let audioKey, case let .hostPort(host, _) = connection.endpoint else { return nil }
        let queue = server.queue
        let server = server
        do {
            let streamer = try AudioStreamer(
                host: host,
                controlPath: connection.currentPath,
                audioKey: audioKey,
                preferredDisplayID: { [weak server] in server?.audioDisplayID },
                onFailure: { [weak self] in queue.async { self?.audioFailed() } }
            )
            audioStreamer = streamer
            return streamer
        } catch {
            NSLog("SidePane: audio encoder unavailable: %@", String(describing: error))
            return nil
        }
    }

    private func audioFailed() {
        guard !isClosed else { return }
        stopAudio()
        send(.audioUnavailable)
        server.audioChanged(.failed, from: self)
    }

    private func stopAudio() {
        audioStreamer?.stop()
        audioPort = 0
    }

    func setClipboardEnabled(_ enabled: Bool) {
        guard !isClosed, case .streaming = phase else { return }
        isClipboardEnabled = enabled
        if !enabled {
            stopClipboardTransfer()
            clipboardAssembler.reset()
        }
        send(.clipboardSync(enabled: enabled))
    }

    func sendClipboard(_ item: ClipboardItem) {
        guard !isClosed, case .streaming = phase, isClipboardEnabled else { return }
        stopClipboardTransfer()
        var transfer = ClipboardTransfer(item: item, transferID: nextClipboardTransferID)
        nextClipboardTransferID &+= 1
        guard let offer = transfer.next() else { return }
        send(offer)
        clipboardTransfer = transfer
        let timer = DispatchSource.makeTimerSource(queue: server.queue)
        timer.schedule(deadline: .now() + clipboardChunkInterval, repeating: clipboardChunkInterval)
        timer.setEventHandler { [weak self] in self?.sendNextClipboardChunk() }
        timer.resume()
        clipboardTimer = timer
    }

    private func sendNextClipboardChunk() {
        guard !isClipboardChunkInFlight else { return }
        guard !isClosed, var transfer = clipboardTransfer, let message = transfer.next() else {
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

    private func handleClipboardChunk(transferID: UInt32, offset: UInt32, data: Data) {
        guard isClipboardEnabled else { return }
        switch clipboardAssembler.chunk(transferID: transferID, offset: offset, data: data) {
        case let .complete(item):
            server.clipboardReceived(item, from: self)
        case .discarded:
            NSLog("SidePane: clipboard transfer %u discarded", transferID)
        case .pending, .ignored:
            break
        }
    }

    private func tearDownCamera() {
        if let receiver = cameraReceiver {
            cameraOpener = receiver.stop()
        }
        cameraReceiver = nil
    }

    private func forwardKeyframeRequest() {
        lastKeyframeRequest = DispatchTime.now()
        server.pipeline?.requestKeyframe()
    }

    private func send(_ message: ControlMessage, onProcessed: (() -> Void)? = nil) {
        let payload: Data
        if var cipher = outgoingCipher {
            guard let sealed = try? cipher.seal(message.encoded()) else {
                abort()
                return
            }
            outgoingCipher = cipher
            payload = sealed
        } else {
            payload = message.encoded()
        }
        let queue = server.queue
        connection.send(content: ControlFraming.frame(payload), completion: .contentProcessed { _ in
            guard let onProcessed else { return }
            queue.async(execute: onProcessed)
        })
    }
}
