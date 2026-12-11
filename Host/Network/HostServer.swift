import CoreGraphics
import Foundation
import Network
import SidePaneKit

final class HostServer: @unchecked Sendable {
    let queue = DispatchQueue(label: NetworkConstants.controlQueueLabel, qos: .userInitiated)
    let identity: HostIdentity
    let devices: PairedDeviceStore
    let hostName: String
    private(set) var pipeline: VideoPipeline?
    private(set) var display: ClientDisplay?
    private(set) var machineDetails = MachineDetails.empty
    var audioDisplayID: CGDirectDisplayID? { audioDisplayLock.withLock { inputDisplayID } }
    private let onEvent: (HostServerEvent) -> Void
    private lazy var pointer: PointerInjector = {
        let pointer = PointerInjector(queue: queue)
        pointer.modifierFlags = { [weak self] in self?.keyboard.heldModifierFlags ?? [] }
        return pointer
    }()
    private lazy var keyboard = KeyboardInjector(queue: queue)
    private lazy var secretTyper = SecretTyper(queue: queue)
    private let senderLock = NSLock()
    private let audioDisplayLock = NSLock()
    private var inputDisplayID: CGDirectDisplayID?
    private var activeSender: VideoSender?
    private var listener: NWListener?
    private var isListenerFailing = false
    private let wiredMonitor = NWPathMonitor(requiredInterfaceType: .wiredEthernet)
    private var advertisementTimer: DispatchSourceTimer?
    private var appearanceObserver: NSObjectProtocol?
    private var sessions: [ClientSession] = []
    private var activeSession: ClientSession?
    private var trackpadSession: ClientSession?
    private(set) var wantsPhoneTrackpad = false
    private var pairingSession: ClientSession?
    private var isPairingWindowOpen = false
    private(set) var isClipboardEnabled = false
    private(set) var silencesDisplays = true
    private(set) var qualityMode = VideoQualityMode.auto
    let appUsage = AppUsageSampler()
    let mediaUsage = MediaUsageMonitor()
    private var didCheckSpaceShortcuts = false
    private var isChangingDisplay = false
    private var pendingDisplayChange: DisplayChangeRequest?
    private(set) var isDisplayParked = false

    init(
        identity: HostIdentity,
        devices: PairedDeviceStore,
        hostName: String,
        onEvent: @escaping (HostServerEvent) -> Void
    ) {
        self.identity = identity
        self.devices = devices
        self.hostName = hostName
        self.onEvent = onEvent
    }

    func start() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let details = MachineDetails.load()
            self?.queue.async {
                self?.machineDetails = details
                self?.refreshAdvertisement()
            }
        }
        appearanceObserver = DistributedNotificationCenter.default().addObserver(
            forName: HostAppearance.changedNotification, object: nil, queue: nil
        ) { [weak self] _ in
            self?.queue.async { self?.activeSession?.sendAppearance(isDark: HostAppearance.isDark) }
        }
        queue.async { [self] in
            startListener()
            wiredMonitor.pathUpdateHandler = { [weak self] _ in self?.refreshAdvertisement() }
            wiredMonitor.start(queue: queue)
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + NetworkConstants.advertisementRefreshInterval, repeating: NetworkConstants.advertisementRefreshInterval)
            timer.setEventHandler { [weak self] in self?.refreshAdvertisement() }
            timer.resume()
            advertisementTimer = timer
        }
    }

    private func refreshAdvertisement() {
        guard let listener else { return }
        let service = makeService()
        guard listener.service?.txtRecordObject != service.txtRecordObject else { return }
        listener.service = service
        NSLog("SidePane: advertising wired=%@ model=%@ tailscale=%@", WiredAddress.currentIPv4() ?? "none", machineDetails.modelName ?? "none", machineDetails.tailscaleName ?? "none")
    }

    private func makeService() -> NWListener.Service {
        var txtRecord = NWTXTRecord([SidePaneConstants.fingerprintTXTKey: identity.fingerprint])
        if let wiredAddress = WiredAddress.currentIPv4() {
            txtRecord[SidePaneConstants.wiredAddressTXTKey] = wiredAddress
        }
        if let modelName = machineDetails.modelName {
            txtRecord[SidePaneConstants.modelTXTKey] = modelName
        }
        return NWListener.Service(type: SidePaneConstants.bonjourServiceType, txtRecord: txtRecord)
    }

    func setPipeline(_ newPipeline: VideoPipeline?, display newDisplay: ClientDisplay?, closing reason: ByeReason = .closing) {
        queue.async { [self] in
            isDisplayParked = false
            if pipeline !== newPipeline {
                let previous = pipeline
                pipeline = newPipeline
                display = newPipeline == nil ? nil : newDisplay
                let bye: ByeReason = newPipeline == nil ? .displayUnavailable : reason
                if let activeSession, bye == .replaced {
                    NSLog("SidePane: bye replaced device=%@", activeSession.deviceName)
                }
                activeSession?.close(bye: bye)
                previous?.stop()
            }
            isChangingDisplay = false
            pendingDisplayChange = nil
            resumeSessionsAwaitingDisplay()
        }
    }

    func parkDisplay() {
        queue.async { [self] in
            isDisplayParked = true
            let previous = pipeline
            pipeline = nil
            display = nil
            activeSession?.close(bye: .closing)
            previous?.stop()
            NSLog("SidePane: display parked")
        }
    }

    func suspendPipeline() {
        queue.async { [self] in pipeline?.stop() }
    }

    func replacePipeline(_ newPipeline: VideoPipeline, display newDisplay: ClientDisplay, sequence: UInt16?) {
        queue.async { [self] in
            let previous = pipeline
            pipeline = newPipeline
            display = newDisplay
            if previous !== newPipeline {
                previous?.stop()
            }
            NSLog(
                "SidePane: pipeline replaced display=%dx%d video=%dx%d",
                newDisplay.streamWidth, newDisplay.streamHeight, newPipeline.videoSize.width, newPipeline.videoSize.height
            )
            finishDisplayChange(sequence: sequence)
        }
    }

    func resumePipeline(sequence: UInt16?) {
        queue.async { [self] in
            NSLog("SidePane: display change failed, keeping the previous display")
            finishDisplayChange(sequence: sequence)
        }
    }

    func requestDisplayChange(_ request: DisplayChangeRequest, from session: ClientSession) {
        guard activeSession === session, let display, let pipeline else { return }
        guard !isChangingDisplay else {
            pendingDisplayChange = request
            return
        }
        guard request.display != display || request.display.videoSize(requested: request.video) != pipeline.videoSize else {
            session.sendDisplayChanged(sequence: request.sequence, display: display, video: pipeline.videoSize)
            return
        }
        NSLog(
            "SidePane: client asked to change display to %dx%d@%dx video=%dx%d seq=%d",
            request.display.pixelWidth, request.display.pixelHeight, request.display.scale, request.video.width, request.video.height, request.sequence
        )
        isChangingDisplay = true
        onEvent(.displayChangeRequested(request))
    }

    private func finishDisplayChange(sequence: UInt16?) {
        pointer.releaseButton()
        activeSession?.pipelineReplaced(sequence: sequence)
        resumeSessionsAwaitingDisplay()
        guard sequence != nil else { return }
        isChangingDisplay = false
        let pending = pendingDisplayChange
        pendingDisplayChange = nil
        guard let pending, let activeSession else { return }
        requestDisplayChange(pending, from: activeSession)
    }

    func setInputDisplay(_ displayID: CGDirectDisplayID?) {
        audioDisplayLock.withLock { inputDisplayID = displayID }
        queue.async { [self] in pointer.setDisplay(displayID) }
    }

    func injectInput(_ event: InputEvent, from session: ClientSession) {
        if trackpadSession === session {
            pointer.inject(event, confinement: .allDisplays)
            return
        }
        guard activeSession === session else { return }
        if event.kind == .spaceSwipe, !didCheckSpaceShortcuts {
            didCheckSpaceShortcuts = true
            onEvent(.spaceShortcuts(enabled: SymbolicHotKeys.areSpaceShortcutsEnabled()))
        }
        pointer.inject(event)
    }

    func injectKey(usage: UInt16, isDown: Bool, from session: ClientSession) {
        guard activeSession === session else { return }
        keyboard.handle(usage: usage, isDown: isDown)
    }

    func injectText(_ text: String, from session: ClientSession) {
        guard activeSession === session else { return }
        keyboard.type(text)
    }

    func typeSecret(_ text: String, from session: ClientSession) {
        guard activeSession === session else { return }
        secretTyper.type(text, before: { [weak self] in self?.keyboard.releaseAll() }) { [weak session] result in
            session?.sendSecretTextResult(result)
        }
    }

    func setCameraEnabled(_ enabled: Bool) {
        queue.async { [self] in
            if enabled {
                activeSession?.startCamera()
            } else {
                activeSession?.stopCamera()
            }
        }
    }

    func setMicEnabled(_ enabled: Bool) {
        queue.async { [self] in
            if enabled {
                activeSession?.startMic()
            } else {
                activeSession?.stopMic()
            }
        }
    }

    func blackHoleRemoved() {
        queue.async { [self] in activeSession?.micFailed(.blackHoleMissing) }
    }

    func setAudioEnabled(_ enabled: Bool) {
        queue.async { [self] in activeSession?.requestAudio(enabled) }
    }

    func setClipboardEnabled(_ enabled: Bool) {
        queue.async { [self] in
            isClipboardEnabled = enabled
            activeSession?.setClipboardEnabled(enabled)
            activeSession?.sendHostSettings()
        }
    }

    func setDisplaysSilenced(_ silenced: Bool) {
        queue.async { [self] in
            silencesDisplays = silenced
            activeSession?.sendHostSettings()
        }
    }

    func setQualityMode(_ mode: VideoQualityMode) {
        queue.async { [self] in
            qualityMode = mode
            activeSession?.qualityModeChanged()
        }
    }

    func changeSetting(_ change: HostSettingChange, from session: ClientSession) {
        guard activeSession === session else { return }
        onEvent(.settingChanged(change))
    }

    func openMacSettings(_ pane: MacSettingsPane, from session: ClientSession) {
        guard activeSession === session else { return }
        DispatchQueue.main.async { MacSystemSettings.open(pane) }
    }

    func otherDeviceNames(excluding deviceID: UUID?) -> [String] {
        let names = devices.all().filter { $0.key != deviceID }.map { String($0.value.name.prefix(ControlConstants.maxDeviceNameCharacters)) }.sorted()
        return Array(names.prefix(ControlConstants.maxOtherDeviceNames))
    }

    func forgetOtherDevices(from session: ClientSession) {
        guard activeSession === session, let keptID = session.deviceID else { return }
        devices.removeAll(except: keptID)
        for other in sessions where other.deviceID.map({ $0 != keptID }) ?? false {
            other.close(bye: .closing)
        }
        NSLog("SidePane: other paired devices forgotten")
        session.sendHostSettings()
    }

    func sendClipboard(_ item: ClipboardItem) {
        queue.async { [self] in activeSession?.sendClipboard(item) }
    }

    func clipboardReceived(_ item: ClipboardItem, from session: ClientSession) {
        guard activeSession === session else { return }
        onEvent(.clipboard(item))
    }

    func audioChanged(_ state: HostAudioState, from session: ClientSession) {
        guard activeSession === session else { return }
        onEvent(.audio(state))
    }

    func micChanged(_ state: HostMicState, from session: ClientSession) {
        guard activeSession === session else { return }
        onEvent(.mic(state))
    }

    func cameraChanged(_ status: CameraStatus, from session: ClientSession) {
        guard activeSession === session else { return }
        onEvent(.camera(status))
    }

    func setPhoneTrackpadWanted(_ wanted: Bool, from session: ClientSession) {
        guard activeSession === session, wantsPhoneTrackpad != wanted else { return }
        NSLog("SidePane: phone trackpad %@", wanted ? "wanted" : "not wanted")
        wantsPhoneTrackpad = wanted
        guard !wanted else { return }
        trackpadSession?.close(bye: .trackpadEnded)
    }

    func trackpadAuthenticated(_ session: ClientSession) {
        let previous = trackpadSession
        trackpadSession = session
        if let previous, previous !== session {
            pointer.releaseButton()
            previous.close(bye: .closing)
        }
        NSLog("SidePane: trackpad connected device=%@", session.deviceName)
        activeSession?.sendTrackpadStatus(true)
    }

    func displayUnchanged() {
        queue.async { [self] in resumeSessionsAwaitingDisplay() }
    }

    func activeDeviceName(other deviceID: UUID) -> String? {
        guard let activeSession, activeSession.deviceID != deviceID else { return nil }
        return activeSession.deviceName
    }

    func requestDisplay(_ requested: ClientDisplay, video: VideoSize, deviceID: UUID) {
        NSLog(
            "SidePane: client asked for display %dx%d@%dx video=%dx%d",
            requested.pixelWidth, requested.pixelHeight, requested.scale, video.width, video.height
        )
        let replacesActive = activeSession.map { $0.deviceID != deviceID } ?? false
        onEvent(.displayRequested(requested, video: video, replacesActive: replacesActive))
    }

    func setPairingWindowOpen(_ open: Bool) {
        queue.async { [self] in
            isPairingWindowOpen = open
            NSLog("SidePane: pairing window %@", open ? "open" : "closed")
            guard !open else { return }
            pairingSession?.cancelPairing()
        }
    }

    func confirmPairing(_ accepted: Bool) {
        queue.async { [self] in pairingSession?.hostConfirmedPairing(accepted) }
    }

    func forgetPairedDevices() {
        queue.async { [self] in
            devices.removeAll()
            for session in sessions {
                session.close(bye: .closing)
            }
            NSLog("SidePane: paired devices forgotten")
        }
    }

    func deliver(_ frame: HostEncodedFrame) {
        let sender = senderLock.withLock { activeSender }
        sender?.submit(frame)
    }

    func claimPairing(_ session: ClientSession) -> Bool {
        guard isPairingWindowOpen, pairingSession == nil else { return false }
        pairingSession = session
        return true
    }

    func pairingCodeReady(_ session: ClientSession, code: String, deviceName: String) {
        guard pairingSession === session else { return }
        NSLog("SidePane: pairing code shown for %@", deviceName)
        onEvent(.pairingCode(code: code, deviceName: deviceName))
    }

    func pairingEnded(_ session: ClientSession, paired: Bool) {
        guard pairingSession === session else { return }
        pairingSession = nil
        onEvent(.pairingEnded(paired: paired))
    }

    func sessionAuthenticated(_ session: ClientSession, sender: VideoSender) {
        let previous = activeSession
        activeSession = session
        didCheckSpaceShortcuts = false
        wantsPhoneTrackpad = false
        senderLock.withLock { activeSender = sender }
        if let previous, previous !== session {
            pointer.releaseAll()
            pointer.endGestures()
            keyboard.releaseAll()
            let reason: ByeReason = previous.deviceID == session.deviceID ? .closing : .replaced
            if reason == .replaced {
                NSLog("SidePane: bye replaced device=%@", previous.deviceName)
            }
            previous.close(bye: reason)
        }
        pipeline?.start()
        pipeline?.requestKeyframe()
        session.sendTrackpadStatus(trackpadSession != nil)
        session.sendAppearance(isDark: HostAppearance.isDark)
        onEvent(.connected(deviceName: session.deviceName))
    }

    func reportFrameRate(_ framesPerSecond: Double, from session: ClientSession) {
        guard activeSession === session else { return }
        onEvent(.frameRate(framesPerSecond))
    }

    func sessionClosed(_ session: ClientSession) {
        sessions.removeAll { $0 === session }
        if pairingSession === session {
            pairingSession = nil
            onEvent(.pairingEnded(paired: false))
        }
        if trackpadSession === session {
            trackpadSession = nil
            pointer.releaseButton()
            NSLog("SidePane: trackpad disconnected")
            activeSession?.sendTrackpadStatus(false)
            return
        }
        guard activeSession === session else { return }
        activeSession = nil
        wantsPhoneTrackpad = false
        pendingDisplayChange = nil
        pointer.releaseAll()
        pointer.endGestures()
        keyboard.releaseAll()
        senderLock.withLock { activeSender = nil }
        pipeline?.stop()
        onEvent(.disconnected(endedByUser: session.receivedBye == .ended))
    }

    private func resumeSessionsAwaitingDisplay() {
        for session in sessions {
            session.displayChanged()
        }
    }

    private func startListener() {
        guard listener == nil, let port = NWEndpoint.Port(rawValue: SidePaneConstants.controlPort) else { return }
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.allowLocalEndpointReuse = true
        parameters.serviceClass = .responsiveData
        let listener: NWListener
        do {
            listener = try NWListener(using: parameters, on: port)
        } catch {
            NSLog("SidePane: listener failed: %@", String(describing: error))
            listenerFailed()
            return
        }
        listener.service = makeService()
        listener.stateUpdateHandler = { [weak self] state in self?.handleListener(state) }
        listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
        listener.start(queue: queue)
        self.listener = listener
    }

    private func handleListener(_ state: NWListener.State) {
        switch state {
        case .ready:
            NSLog("SidePane: listening on %d pk=%@", SidePaneConstants.controlPort, identity.fingerprint)
            guard isListenerFailing else { return }
            isListenerFailing = false
            onEvent(.listenerReady)
        case .failed(let error):
            NSLog("SidePane: listener failed: %@", String(describing: error))
            listener?.cancel()
            listener = nil
            listenerFailed()
        default:
            break
        }
    }

    private func listenerFailed() {
        if !isListenerFailing {
            isListenerFailing = true
            onEvent(.listenerFailed)
        }
        queue.asyncAfter(deadline: .now() + NetworkConstants.listenerRetryInterval) { [weak self] in
            self?.startListener()
        }
    }

    private func accept(_ connection: NWConnection) {
        let pending = sessions.filter { $0.isAwaitingHandshake && $0 !== pairingSession }
        if pending.count >= NetworkConstants.maxPendingSessions, let oldest = pending.first {
            NSLog("SidePane: too many pending connections, dropping the oldest")
            oldest.abort()
        }
        let session = ClientSession(connection: connection, server: self)
        sessions.append(session)
        session.start()
    }
}
