import AVFoundation
import GameController
import Network
import SidePaneKit
import SwiftUI
import UIKit

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var targets: [HostTarget] = [] {
        didSet { updateAutoConnect() }
    }
    @Published private(set) var autoConnectFingerprint: String?
    @Published private(set) var autoConnectStartedAt: Date?
    @Published private(set) var screen = AppScreen.hosts {
        didSet { warnAboutBatteryIfNeeded() }
    }
    @Published private(set) var connectingTargetID: String?
    @Published var alertMessage: String? {
        didSet {
            if alertMessage != nil {
                cancelAutoConnect()
            }
        }
    }
    @Published private(set) var alertRetryTitle = ConnectionFailure.dropped.retryTitle
    @Published private(set) var alertOffersTrackpad = false
    @Published private(set) var trackpadMode: TrackpadMode
    @Published private(set) var isPhoneTrackpadConnected = false
    @Published private(set) var isCameraOn = false
    @Published private(set) var cameraPreviewSession: AVCaptureSession?
    @Published private(set) var cameraLens: CameraLens
    @Published private(set) var activeCameraLens: CameraLens
    @Published private(set) var micInputs: [MicInput] = []
    @Published private(set) var micInput: MicInput?
    @Published private(set) var audioOutputName = ""
    let cameraLenses: [CameraLens]
    @Published private(set) var isAudioOn = false {
        didSet { updateVolumeForwarding() }
    }
    @Published private(set) var isMicOn = false
    @Published private(set) var streamNotice: String?
    @Published private(set) var isKeyboardOpen = false
    @Published private(set) var videoBottomInset: CGFloat = 0
    private var keyboardInset: CGFloat = 0
    @Published private(set) var connectionPath: HostLink?
    @Published private(set) var connectedArtwork: UIImage?
    @Published private(set) var hasHardwareKeyboard = false
    @Published var swapsCommandAndOption = UserDefaults.standard.bool(forKey: AppConstants.swapsCommandAndOptionKey) {
        didSet {
            UserDefaults.standard.set(swapsCommandAndOption, forKey: AppConstants.swapsCommandAndOptionKey)
            touchInputView.swapsCommandAndOption = swapsCommandAndOption
        }
    }

    let displayView = VideoDisplayView()
    let touchInputView = TouchInputView()
    private(set) lazy var softKeyboardView: SoftKeyboardInputView = {
        let view = SoftKeyboardInputView()
        view.onOutputs = { [weak self] outputs in self?.sendKeyboard(outputs) }
        view.onClose = { [weak self] in self?.keyboardClosed() }
        touchInputView.addSubview(view)
        return view
    }()
    private lazy var volumeForwarder: VolumeKeyForwarder = {
        let forwarder = VolumeKeyForwarder()
        forwarder.onStep = { [weak self] usage in
            self?.connection?.sendKey(usage: usage, isDown: true)
            self?.connection?.sendKey(usage: usage, isDown: false)
        }
        return forwarder
    }()
    let telemetry = TelemetryModel()
    let performance = PerformanceModel()
    let battery = BatteryMonitor()
    let hostSettings = HostSettingsModel()
    let macPassword = MacPasswordModel()
    private let store = HostStore()
    private let browser = HostBrowser()
    private let pathMonitor = NWPathMonitor(requiredInterfaceType: .wifi)
    private var wifiSubnet = WiFiSubnet.current()
    private let clock = SharedClock()
    private let identity: ClientIdentity
    private var display: ClientDisplay
    private let pipeline: VideoPipeline
    private let clipboard = ClientClipboard()
    private var discovered: [DiscoveredHost] = []
    private var connection: HostConnection?
    private var activeSession: ActiveSession?
    private var reconnectTask: Task<Void, Never>?
    private let localProbe = LocalRouteProbe()
    private var localProbeTask: Task<Void, Never>?
    private var localReturnAt: UInt64?
    private var localReturnFailures = 0
    private var failuresSinceStreaming = 0
    private var didHandleLaunchOptions = false
    private var isAutoConnectArmed = false
    private var suppressesAutoConnect = false
    private var isAutomaticAttempt = false
    private var isTrackpadAttempt = false
    private var autoConnectTask: Task<Void, Never>?
    private var wentToBackgroundOnHosts = false
    private var isHostSheetPresented = false
    private var lastAttempt: ConnectionAttempt?
    private var pairingFallback: HostAddress?
    private var reconnectingSince: ContinuousClock.Instant?
    private var streamNoticeTask: Task<Void, Never>?
    private var batteryWarning = BatteryWarningTracker()
    private var isAudioEnabled = UserDefaults.standard.object(forKey: AppConstants.audioEnabledKey) as? Bool ?? true {
        didSet { UserDefaults.standard.set(isAudioEnabled, forKey: AppConstants.audioEnabledKey) }
    }
    @Published private(set) var locksLandscape = OrientationLock.locksLandscape
    @Published private(set) var prefersMoreSpace = UserDefaults.standard.bool(forKey: AppConstants.prefersMoreSpaceKey) {
        didSet { UserDefaults.standard.set(prefersMoreSpace, forKey: AppConstants.prefersMoreSpaceKey) }
    }
    let device = ClientDevice.current
    private var rotationStartedAt: ContinuousClock.Instant?
    private var rotationNoticeTask: Task<Void, Never>?
    private var moreSpaceBeforeResize: Bool?
    private var isObservingHardwareKeyboard = false
    private var isObservingSoftKeyboardFrame = false
    private var isObservingAudioRoute = false

    private var nativeDisplay: ClientDisplay {
        ClientDisplay(nativeOf: UIScreen.main, prefersMoreSpace: prefersMoreSpace)
    }

    private func displayToRequest(_ orientation: DisplayOrientation) -> ClientDisplay {
        let full = nativeDisplay.oriented(locksToLandscape ? .landscape : orientation)
        let screenHeight = UIScreen.main.bounds.height
        guard keyboardInset > 0, screenHeight > keyboardInset else { return full }
        return full.keepingTop(fraction: Double((screenHeight - keyboardInset) / screenHeight))
    }

    private var locksToLandscape: Bool {
        locksLandscape || device.isPhone
    }

    init() {
        identity = ClientIdentity(deviceID: store.deviceID, deviceName: UIDevice.current.model, privateKey: store.privateKey)
        display = ClientDisplay(nativeOf: UIScreen.main, prefersMoreSpace: UserDefaults.standard.bool(forKey: AppConstants.prefersMoreSpaceKey))
        pipeline = VideoPipeline(renderer: displayView.renderer, clock: clock)
        let screen = UIScreen.main
        EventLog.write("screen bounds=\(screen.bounds.size) scale=\(screen.scale) native=\(screen.nativeBounds.size) nativeScale=\(screen.nativeScale) mode=\(screen.currentMode.map { "\($0.size)" } ?? "-")")
        let savedMode = UserDefaults.standard.string(forKey: TrackpadUIConstants.modeKey).flatMap(TrackpadMode.init(rawValue:))
        trackpadMode = savedMode.flatMap { TrackpadMode.available(on: ClientDevice.current).contains($0) ? $0 : nil } ?? .off
        let lenses = CameraLens.available()
        let savedLens = CameraLens.saved()
        cameraLenses = lenses
        cameraLens = lenses.contains(savedLens) ? savedLens : .front
        activeCameraLens = lenses.contains(savedLens) ? savedLens : .front
        touchInputView.onInput = { [weak self] event in
            self?.noteCursorMoves([event])
            self?.connection?.sendInput(event)
        }
        touchInputView.onInputs = { [weak self] events in
            self?.noteCursorMoves(events)
            self?.connection?.sendInputs(events)
        }
        touchInputView.swapsCommandAndOption = swapsCommandAndOption
        touchInputView.onKey = { [weak self] usage, isDown in self?.connection?.sendKey(usage: usage, isDown: isDown) }
        touchInputView.onOrientationChange = { [weak self] orientation in self?.orientationChanged(orientation) }
        pipeline.onSnapshot = { [weak telemetry, weak performance] snapshot in
            Task { @MainActor in
                telemetry?.update(snapshot)
                performance?.update(snapshot)
            }
        }
        pipeline.setPublishesSnapshots(true)
        clipboard.onSend = { [weak self] item in self?.connection?.sendClipboard(item) }
        clipboard.onNotice = { [weak self] notice in self?.showNotice(notice) }
        macPassword.onSend = { [weak self] password in self?.connection?.sendHostRequest(.secretText(password)) }
        macPassword.onNotice = { [weak self] notice in self?.showNotice(notice) }
        battery.onChange = { [weak self] reading in self?.batteryChanged(reading) }
        battery.start()
        browser.onChange = { [weak self] hosts in
            self?.discovered = hosts
            self?.rebuildTargets()
        }
        pathMonitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor in self?.wifiChanged() }
        }
        pathMonitor.start(queue: .main)
        rebuildTargets()
    }

    func appeared() {
        browser.start()
        observeHardwareKeyboard()
        observeSoftKeyboardFrame()
        observeAudioRoute()
        guard !didHandleLaunchOptions else { return }
        didHandleLaunchOptions = true
        if LaunchOptions.showTelemetryHUD {
            telemetry.setVisible(true)
            screen = .stream(StreamStatus(hostName: AppConstants.debugHostName, isReconnecting: false, notice: nil))
            return
        }
        guard let address = LaunchOptions.autoConnectAddress else {
            armAutoConnect()
            return
        }
        connect(to: address)
    }

    func setHostSheetPresented(_ isPresented: Bool) {
        isHostSheetPresented = isPresented
        if isPresented {
            cancelAutoConnect()
        }
    }

    func cancelAutoConnect() {
        isAutoConnectArmed = false
        stopAutoConnectCountdown()
    }

    func connect(_ target: HostTarget) {
        connect(target, isAutomatic: false)
    }

    private func connect(_ target: HostTarget, isAutomatic: Bool, asTrackpad: Bool = false) {
        guard connection == nil else { return }
        cancelAutoConnect()
        startAttempt(isAutomatic: isAutomatic, asTrackpad: asTrackpad)
        lastAttempt = .target(target)
        failuresSinceStreaming = 0
        connectingTargetID = target.id
        guard let savedHost = target.savedHost else {
            startPairing(endpoint: target.endpoint)
            return
        }
        let endpoints = [target.wiredEndpoint, target.endpoint, target.tailscaleEndpoint].compactMap { $0 }
        startSession(ActiveSession(host: savedHost, endpoint: endpoints[0], fallbackEndpoints: Array(endpoints.dropFirst()), route: endpoints))
    }

    func connect(to address: HostAddress) {
        connect(to: address, asTrackpad: false)
    }

    private func connect(to address: HostAddress, asTrackpad: Bool) {
        guard connection == nil else { return }
        cancelAutoConnect()
        startAttempt(isAutomatic: false, asTrackpad: asTrackpad)
        lastAttempt = .address(address)
        failuresSinceStreaming = 0
        connectingTargetID = address.host
        if let savedHost = store.host(at: address) {
            startSession(ActiveSession(host: savedHost, endpoint: address.endpoint))
            return
        }
        guard let anyHost = store.hosts.first else {
            startPairing(endpoint: address.endpoint)
            return
        }
        EventLog.write("new address \(address.host), trying paired hosts before pairing")
        pairingFallback = address
        startSession(ActiveSession(host: anyHost, endpoint: address.endpoint))
    }

    private func startAttempt(isAutomatic: Bool, asTrackpad: Bool) {
        isAutomaticAttempt = isAutomatic
        isTrackpadAttempt = asTrackpad
        if !isAutomatic {
            suppressesAutoConnect = false
        }
    }

    func retryLastConnection() {
        switch lastAttempt {
        case let .target(target):
            connect(targets.first { $0.id == target.id } ?? target)
        case let .address(address):
            connect(to: address)
        case nil:
            break
        }
    }

    func useAsTrackpad() {
        switch lastAttempt {
        case let .target(target):
            connect(targets.first { $0.id == target.id } ?? target, isAutomatic: false, asTrackpad: true)
        case let .address(address):
            connect(to: address, asTrackpad: true)
        case nil:
            break
        }
    }

    func endTrackpad() {
        guard case .trackpad = screen else { return }
        EventLog.write("trackpad ended on phone")
        connection?.leave()
        connection = nil
        activeSession = nil
        suppressesAutoConnect = true
        leaveTrackpadScreen()
    }

    func setTrackpadMode(_ mode: TrackpadMode) {
        guard mode != trackpadMode else { return }
        trackpadMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: TrackpadUIConstants.modeKey)
        EventLog.write("trackpad mode \(mode.rawValue)")
        connection?.setPhoneTrackpadWanted(mode == .phone)
        if mode == .floating {
            telemetry.setVisible(false)
        }
    }

    func sendTrackpad(_ events: [InputEvent]) {
        connection?.sendInputs(events)
    }

    private func leaveTrackpadScreen() {
        connectingTargetID = nil
        OrientationLock.setAllowsPhonePortrait(false)
        screen = .hosts
    }

    private func trackpadFailed(_ failure: ConnectionFailure) {
        EventLog.write("trackpad connection failed: \(failure)")
        activeSession = nil
        suppressesAutoConnect = true
        leaveTrackpadScreen()
        guard failure != .trackpadEnded else { return }
        alertOffersTrackpad = false
        alertRetryTitle = failure.retryTitle
        alertMessage = failure.message
    }

    func forget(_ target: HostTarget) {
        guard let fingerprint = target.savedHost?.fingerprint else { return }
        store.remove(fingerprint: fingerprint)
        rebuildTargets()
    }

    func acceptPairing() {
        guard case var .pairing(prompt) = screen, !prompt.isWaitingForMac else { return }
        prompt.isWaitingForMac = true
        screen = .pairing(prompt)
        connection?.confirmPairing(true)
    }

    func cancelPairing() {
        connection?.confirmPairing(false)
        connection = nil
        connectingTargetID = nil
        screen = .hosts
    }

    func toggleLandscapeLock() {
        locksLandscape.toggle()
        UserDefaults.standard.set(locksLandscape, forKey: AppConstants.locksLandscapeKey)
        EventLog.write("landscape lock \(locksLandscape ? "on" : "off")")
        OrientationLock.apply()
    }

    func setPrefersMoreSpace(_ value: Bool) {
        guard value != prefersMoreSpace else { return }
        let previous = prefersMoreSpace
        prefersMoreSpace = value
        EventLog.write("more space \(value ? "on" : "off")")
        guard let connection, case .stream = screen else { return }
        moreSpaceBeforeResize = moreSpaceBeforeResize ?? previous
        display = displayToRequest(OrientationLock.interfaceOrientation())
        connection.requestDisplay(display)
    }

    func changeHostSetting(_ change: HostSettingChange) {
        EventLog.write("host setting \(change)")
        hostSettings.apply(change)
        connection?.sendHostRequest(.changeHostSetting(change))
    }

    func openMacSettings(_ pane: MacSettingsPane) {
        EventLog.write("open Mac settings \(pane)")
        connection?.sendHostRequest(.openMacSettings(pane))
    }

    func requestMacApps() {
        connection?.sendHostRequest(.appUsageRequest)
    }

    func quitMacApp(_ app: AppUsage) {
        EventLog.write("quit Mac app \(app.name)")
        hostSettings.removeApp(pid: app.pid)
        connection?.sendHostRequest(.quitApp(pid: app.pid))
    }

    func forgetOtherDevices() {
        EventLog.write("forget other devices")
        connection?.sendHostRequest(.forgetOtherDevices)
    }

    func openKeyboard() {
        guard !hasHardwareKeyboard else { return }
        telemetry.setVisible(false)
        isKeyboardOpen = softKeyboardView.becomeFirstResponder()
    }

    func closeKeyboard() {
        guard isKeyboardOpen else { return }
        guard softKeyboardView.isFirstResponder else {
            keyboardClosed()
            return
        }
        _ = softKeyboardView.resignFirstResponder()
    }

    private func updateVolumeForwarding() {
        if connectionPath != nil, !isAudioOn {
            volumeForwarder.start(in: touchInputView)
        } else {
            volumeForwarder.stop()
        }
    }

    func disconnect() {
        stopLocalProbing()
        localReturnAt = nil
        localReturnFailures = 0
        closeKeyboard()
        connectionPath = nil
        connectedArtwork = nil
        cameraPreviewSession = nil
        volumeForwarder.stop()
        finishRotation()
        pairingFallback = nil
        reconnectingSince = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        connection?.leave(reason: .ended)
        connection = nil
        activeSession = nil
        connectingTargetID = nil
        isCameraOn = false
        isMicOn = false
        isAudioOn = false
        clipboard.sessionEnded()
        hostSettings.reset()
        pipeline.stop()
        screen = .hosts
    }

    func toggleCamera() {
        guard let connection else { return }
        isCameraOn.toggle()
        connection.setCameraEnabled(isCameraOn)
    }

    func toggleMic() {
        guard let connection else { return }
        isMicOn.toggle()
        connection.setMicEnabled(isMicOn)
    }

    func selectCameraLens(_ lens: CameraLens) {
        guard lens != cameraLens else { return }
        cameraLens = lens
        lens.save()
        connection?.setCameraLens(lens)
    }

    func selectMicInput(_ id: String) {
        guard id != micInput?.id else { return }
        micInput = micInputs.first { $0.id == id } ?? micInput
        ClientAudioEngine.shared.selectInput(uid: id)
    }

    func useMicAsMacDefault() {
        EventLog.write("use mic as Mac default input")
        connection?.sendHostRequest(.useMicAsMacDefault)
    }

    func toggleAudio() {
        isAudioEnabled = !isAudioOn
        connection?.setAudioEnabled(isAudioEnabled)
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        if case .trackpad = screen {
            guard phase == .background else { return }
            EventLog.write("app went to background, leaving trackpad")
            connection?.leave()
            connection = nil
            activeSession = nil
            leaveTrackpadScreen()
            wentToBackgroundOnHosts = true
            cancelAutoConnect()
            return
        }
        if case .hosts = screen {
            hostsScenePhaseChanged(phase)
            return
        }
        guard case var .stream(status) = screen, activeSession != nil else { return }
        switch phase {
        case .background:
            EventLog.write("app went to background, leaving session")
            softKeyboardView.forgetModifiers()
            stopLocalProbing()
            finishRotation()
            reconnectingSince = nil
            reconnectTask?.cancel()
            reconnectTask = nil
            connection?.leave()
            connection = nil
            isCameraOn = false
            isMicOn = false
            isAudioOn = false
            clipboard.sessionEnded()
            status.isReconnecting = true
            screen = .stream(status)
        case .active:
            guard connection == nil else { return }
            reconnectingSince = nil
            status.isReconnecting = true
            screen = .stream(status)
            reconnect()
        default:
            break
        }
    }

    private func hostsScenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            wentToBackgroundOnHosts = true
            cancelAutoConnect()
        case .active where wentToBackgroundOnHosts:
            wentToBackgroundOnHosts = false
            guard connection == nil, alertMessage == nil, !isHostSheetPresented, !suppressesAutoConnect else { return }
            armAutoConnect()
        default:
            break
        }
    }

    private var autoConnectCandidate: HostTarget? {
        let paired = targets.filter(\.isPaired)
        guard paired.count == 1, let target = paired.first, target.isAvailable else { return nil }
        return target
    }

    private func armAutoConnect() {
        isAutoConnectArmed = true
        updateAutoConnect()
    }

    private func updateAutoConnect() {
        guard isAutoConnectArmed, case .hosts = screen, connection == nil, alertMessage == nil, !isHostSheetPresented, let fingerprint = autoConnectCandidate?.savedHost?.fingerprint else {
            stopAutoConnectCountdown()
            return
        }
        guard autoConnectFingerprint != fingerprint else { return }
        stopAutoConnectCountdown()
        autoConnectFingerprint = fingerprint
        autoConnectStartedAt = Date()
        autoConnectTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(AppConstants.autoConnectSeconds))
            guard !Task.isCancelled else { return }
            self?.fireAutoConnect(fingerprint: fingerprint)
        }
    }

    private func fireAutoConnect(fingerprint: String) {
        guard autoConnectFingerprint == fingerprint, let target = targets.first(where: { $0.savedHost?.fingerprint == fingerprint }) else { return }
        EventLog.write("auto connect \(target.name)")
        connect(target, isAutomatic: true)
    }

    private func stopAutoConnectCountdown() {
        autoConnectTask?.cancel()
        autoConnectTask = nil
        if autoConnectFingerprint != nil {
            autoConnectFingerprint = nil
            autoConnectStartedAt = nil
        }
    }

    private func startPairing(endpoint: NWEndpoint) {
        let connection = makeConnection(endpoint: endpoint, mode: .pairing)
        self.connection = connection
        connection.start()
    }

    private func startSession(_ session: ActiveSession) {
        activeSession = session
        EventLog.write("session endpoint \(session.endpoint) fallbacks \(session.fallbackEndpoints)")
        let connection = makeConnection(endpoint: session.endpoint, mode: .session(session.host))
        if !session.fallbackEndpoints.isEmpty {
            connection.connectTimeout = NetworkConstants.connectTimeoutWithFallback
        }
        connection.isAutomatic = isAutomaticAttempt
        connection.role = isTrackpadAttempt ? .trackpad : .screen
        self.connection = connection
        connection.start()
    }

    private func makeConnection(endpoint: NWEndpoint, mode: HostConnectionMode) -> HostConnection {
        display = nativeDisplay.oriented(locksToLandscape ? .landscape : OrientationLock.interfaceOrientation())
        let connection = HostConnection(endpoint: endpoint, mode: mode, identity: identity, display: display, pipeline: pipeline, clock: clock) { [weak self] sender, event in
            self?.handle(event, from: sender)
        }
        connection.knownHosts = store.hosts
        connection.wantsAudio = isAudioEnabled
        connection.cameraLens = cameraLens
        return connection
    }

    private func handle(_ event: HostConnectionEvent, from sender: HostConnection) {
        guard sender === connection else { return }
        switch event {
        case let .pairingCode(code, hostName):
            screen = .pairing(PairingPrompt(code: code, hostName: hostName))
            guard LaunchOptions.autoAcceptPairing else { return }
            acceptPairing()
        case let .paired(host, address):
            store.save(host, address: address)
            rebuildTargets()
            connection = nil
            screen = .hosts
            isAutomaticAttempt = false
            startSession(ActiveSession(host: host, endpoint: sender.endpoint))
        case let .streaming(host, address, displaySize):
            EventLog.write("streaming from \(sender.endpoint)")
            softKeyboardView.forgetModifiers()
            pairingFallback = nil
            reconnectingSince = nil
            if let session = activeSession {
                activeSession = session.route.first.map {
                    ActiveSession(host: host, endpoint: $0, fallbackEndpoints: Array(session.route.dropFirst()), route: session.route)
                } ?? ActiveSession(host: host, endpoint: session.endpoint, fallbackEndpoints: session.fallbackEndpoints)
            }
            connectingTargetID = nil
            failuresSinceStreaming = 0
            clipboard.sessionStarted()
            applyDisplaySize(displaySize)
            if keyboardInset > 0 {
                display = displayToRequest(OrientationLock.interfaceOrientation())
                connection?.requestDisplay(display)
            }
            if let address, !address.isTailscale || store.tailscaleAddress(for: host.fingerprint) == nil {
                store.setLastAddress(address, for: host.fingerprint)
                rebuildTargets()
            }
            connectionPath = link(for: sender.endpoint, address: address)
            connectedArtwork = store.artwork(for: host.fingerprint)
            macPassword.setHost(fingerprint: host.fingerprint)
            updateVolumeForwarding()
            sender.setPhoneTrackpadWanted(trackpadMode == .phone)
            performance.reset()
            screen = .stream(StreamStatus(hostName: host.name, isReconnecting: false, notice: nil))
            startLocalProbing()
        case let .trackpadReady(host):
            EventLog.write("trackpad session ready on \(sender.endpoint)")
            connectingTargetID = nil
            OrientationLock.setAllowsPhonePortrait(true)
            screen = .trackpad(hostName: host.name)
        case let .hostAppearance(isDark):
            softKeyboardView.applyHostAppearance(isDark: isDark)
        case let .hostStats(stats):
            performance.updateHost(stats)
        case let .hostSettings(settings):
            hostSettings.update(settings)
        case let .appUsage(apps):
            hostSettings.updateApps(apps)
        case let .appIcon(pid, icon):
            hostSettings.updateIcon(icon, for: pid)
        case let .trackpadStatus(connected):
            EventLog.write("phone trackpad \(connected ? "connected" : "disconnected")")
            isPhoneTrackpadConnected = connected
        case let .hostDetails(fingerprint, modelName, tailscaleName, artwork):
            store.saveDetails(modelName: modelName, artwork: artwork, for: fingerprint)
            if fingerprint == activeSession?.host.fingerprint {
                connectedArtwork = store.artwork(for: fingerprint)
            }
            if !tailscaleName.isEmpty {
                store.setLastAddress(HostAddress(host: tailscaleName), for: fingerprint)
            }
            rebuildTargets()
        case let .camera(status):
            cameraChanged(status)
        case let .cameraPreview(session):
            cameraPreviewSession = session
        case let .cameraLens(lens):
            activeCameraLens = lens
        case let .mediaUsage(usage):
            hostSettings.updateMediaUsage(usage)
        case let .secretTextResult(result):
            macPassword.showResult(result)
        case let .mic(status):
            micChanged(status)
        case let .micOff(reason):
            EventLog.write("mic off \(reason)")
            isMicOn = false
            showNotice(reason.notice)
        case let .audio(isOn, notice):
            EventLog.write("audio \(isOn ? "on" : "off")")
            isAudioOn = isOn
            if let notice {
                showNotice(notice)
            }
        case let .audioChoice(enabled):
            isAudioEnabled = enabled
        case let .clipboardSync(enabled):
            clipboard.syncChanged(enabled)
        case let .clipboard(item):
            clipboard.apply(item)
        case let .displayChangeRequested(sequence):
            rotationStarted(sequence: sequence)
        case let .displayChanged(sequence, displaySize, videoSize):
            rotationApplied(sequence: sequence, displaySize: displaySize, videoSize: videoSize)
        case let .displayChangeRefused(_, displaySize):
            let revertsMoreSpace = moreSpaceBeforeResize
            finishRotation()
            applyDisplaySize(displaySize)
            guard let revertsMoreSpace else {
                showNotice(AppConstants.rotationRefusedNotice)
                return
            }
            prefersMoreSpace = revertsMoreSpace
            display = displayToRequest(OrientationLock.interfaceOrientation())
            connection?.requestDisplay(display)
            showNotice(AppConstants.resizeRefusedNotice)
        case let .failed(failure):
            stopLocalProbing()
            finishRotation()
            connection = nil
            isCameraOn = false
            isMicOn = false
            isAudioOn = false
            isPhoneTrackpadConnected = false
            clipboard.sessionEnded()
            guard sender.role == .screen else {
                trackpadFailed(failure)
                return
            }
            handleFailure(failure)
        }
    }

    private func startLocalProbing() {
        stopLocalProbing()
        noteLocalReturnOutcome()
        guard connectionPath == .tailscale, localReturnFailures < NetworkConstants.localReturnMaxFailures else { return }
        let interval = NetworkConstants.localProbeInterval * (1 << localReturnFailures)
        localProbeTask = Task { [weak self] in
            var successes = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self else { return }
                guard let local = self.localEndpointForActiveHost() else {
                    successes = 0
                    continue
                }
                successes = await self.localProbe.check(local) ? successes + 1 : 0
                guard !Task.isCancelled, successes >= NetworkConstants.localProbeSuccessesNeeded else { continue }
                self.returnToLocal(local)
                return
            }
        }
    }

    private func localEndpointForActiveHost() -> NWEndpoint? {
        guard let session = activeSession else { return nil }
        if let routed = session.route.first(where: { HostAddress(endpoint: $0)?.isTailscale != true }) {
            return routed
        }
        let discovered = targets.first { $0.origin == .localNetwork && $0.savedHost?.fingerprint == session.host.fingerprint }
        return discovered.map { $0.wiredEndpoint ?? $0.endpoint }
    }

    private func noteLocalReturnOutcome() {
        guard let returnedAt = localReturnAt else { return }
        let elapsed = DispatchTime.now().uptimeNanoseconds &- returnedAt
        guard connectionPath == .tailscale || elapsed >= NetworkConstants.localReturnStableNanoseconds else { return }
        localReturnAt = nil
        if connectionPath == .tailscale, elapsed < NetworkConstants.localReturnStableNanoseconds {
            localReturnFailures += 1
            EventLog.write("local return fell back to Tailscale, failures=\(localReturnFailures)")
        } else {
            localReturnFailures = 0
        }
    }

    private func stopLocalProbing() {
        localProbeTask?.cancel()
        localProbeTask = nil
        localProbe.cancel()
    }

    private func returnToLocal(_ endpoint: NWEndpoint) {
        localProbeTask = nil
        guard case .stream = screen, connectionPath == .tailscale, connection != nil, let session = activeSession else { return }
        EventLog.write("local route \(endpoint) answers again, leaving Tailscale")
        finishRotation()
        connection?.leave()
        connection = nil
        isCameraOn = false
        isMicOn = false
        isAudioOn = false
        clipboard.sessionEnded()
        isAutomaticAttempt = true
        localReturnAt = DispatchTime.now().uptimeNanoseconds
        let fallbacks = session.route.filter { $0 != endpoint }
        startSession(ActiveSession(host: session.host, endpoint: endpoint, fallbackEndpoints: fallbacks, route: [endpoint] + fallbacks))
    }

    private func orientationChanged(_ orientation: DisplayOrientation) {
        display = displayToRequest(orientation)
        connection?.requestDisplay(display)
    }

    private func sendKeyboard(_ outputs: [SoftKeyboardOutput]) {
        for output in outputs {
            switch output {
            case let .text(text):
                connection?.sendText(text)
            case let .key(stroke):
                connection?.sendKey(usage: stroke.usage, isDown: stroke.isDown)
            }
        }
    }

    private func noteCursorMoves(_ events: [InputEvent]) {
        guard isKeyboardOpen, events.contains(where: { AppConstants.cursorMovingInputKinds.contains($0.kind) }) else { return }
        softKeyboardView.resetWord()
    }

    private func observeHardwareKeyboard() {
        guard !isObservingHardwareKeyboard else { return }
        isObservingHardwareKeyboard = true
        hasHardwareKeyboard = GCKeyboard.coalesced != nil
        for name in [Notification.Name.GCKeyboardDidConnect, .GCKeyboardDidDisconnect] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.hardwareKeyboardChanged() }
            }
        }
    }

    private func applyDisplaySize(_ size: CGSize) {
        touchInputView.displaySize = size
        let screen = UIScreen.main.bounds.size
        let sameOrientation = (size.width > size.height) == (screen.width > screen.height)
        guard keyboardInset > 0, sameOrientation, size.width > 0 else {
            videoBottomInset = 0
            return
        }
        let videoHeight = screen.width * size.height / size.width
        videoBottomInset = max(0, (screen.height - videoHeight).rounded())
    }

    private func observeSoftKeyboardFrame() {
        guard !isObservingSoftKeyboardFrame, !device.isPhone else { return }
        isObservingSoftKeyboardFrame = true
        for name in [UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardWillHideNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                let isHiding = notification.name == UIResponder.keyboardWillHideNotification
                let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
                MainActor.assumeIsolated { self?.softKeyboardFrameChanged(isHiding ? nil : frame) }
            }
        }
    }

    private func softKeyboardFrameChanged(_ frame: CGRect?) {
        let screenBounds = UIScreen.main.bounds
        let covered = frame.map { max(0, screenBounds.maxY - $0.minY) } ?? 0
        let inset = softKeyboardView.isFirstResponder && covered < screenBounds.height ? covered.rounded() : 0
        guard abs(inset - keyboardInset) >= 1 else { return }
        keyboardInset = inset
        EventLog.write("keyboard inset \(Int(inset))")
        guard let connection, case .stream = screen else { return }
        display = displayToRequest(OrientationLock.interfaceOrientation())
        connection.requestDisplay(display)
    }

    private func observeAudioRoute() {
        guard !isObservingAudioRoute else { return }
        isObservingAudioRoute = true
        refreshAudioOutput()
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshMicInputs()
                self?.refreshAudioOutput()
            }
        }
    }

    private func refreshAudioOutput() {
        audioOutputName = AudioOutputs.currentName(deviceName: device.name)
    }

    private func refreshMicInputs() {
        guard isMicOn else { return }
        micInputs = MicInputs.available(deviceName: device.name)
        micInput = MicInputs.current(deviceName: device.name)
    }

    private func hardwareKeyboardChanged() {
        hasHardwareKeyboard = GCKeyboard.coalesced != nil
        if hasHardwareKeyboard {
            closeKeyboard()
        }
    }

    private func keyboardClosed() {
        isKeyboardOpen = false
        touchInputView.becomeFirstResponder()
    }

    private func link(for endpoint: NWEndpoint, address: HostAddress?) -> HostLink? {
        if address?.isTailscale == true || HostAddress(endpoint: endpoint)?.isTailscale == true {
            return .tailscale
        }
        guard case let .target(target) = lastAttempt else { return nil }
        if target.wiredEndpoint == endpoint {
            return .wired
        }
        return target.origin == .localNetwork ? .wifi : nil
    }

    private func rotationStarted(sequence: UInt16) {
        rotationStartedAt = .now
        touchInputView.isInputSuspended = true
        rotationNoticeTask?.cancel()
        rotationNoticeTask = Task { [weak self] in
            try? await Task.sleep(for: AppConstants.rotationNoticeDelay)
            guard !Task.isCancelled, let self else { return }
            self.showNotice(self.moreSpaceBeforeResize == nil ? AppConstants.rotatingNotice : AppConstants.resizingNotice)
        }
    }

    private func rotationApplied(sequence: UInt16, displaySize: CGSize, videoSize: CGSize) {
        let startedAt = rotationStartedAt ?? .now
        finishRotation()
        applyDisplaySize(displaySize)
        pipeline.notifyFirstFrame(of: videoSize) {
            EventLog.write("rotation seq=\(sequence) first frame +\(Int((ContinuousClock.now - startedAt) / .milliseconds(1)))ms")
        }
    }

    private func finishRotation() {
        rotationStartedAt = nil
        rotationNoticeTask?.cancel()
        rotationNoticeTask = nil
        moreSpaceBeforeResize = nil
        touchInputView.isInputSuspended = false
        if streamNotice == AppConstants.rotatingNotice || streamNotice == AppConstants.resizingNotice {
            showNotice(nil)
        }
    }

    private func cameraChanged(_ status: CameraStatus) {
        EventLog.write("camera \(status)")
        switch status {
        case .on:
            isCameraOn = true
        case .requested:
            return
        case .off, .denied, .unavailable:
            isCameraOn = false
        }
        showNotice(status.notice)
    }

    private func micChanged(_ status: MicStatus) {
        EventLog.write("mic \(status)")
        switch status {
        case .on:
            isMicOn = true
            refreshMicInputs()
        case .requested:
            return
        case .off, .denied, .unavailable:
            isMicOn = false
        }
        showNotice(status.notice)
    }

    private func batteryChanged(_ reading: BatteryReading) {
        EventLog.write("battery \(reading.percent)% onPower=\(reading.isOnPower)")
        warnAboutBatteryIfNeeded()
    }

    private func warnAboutBatteryIfNeeded() {
        guard case .stream = screen, let reading = battery.reading, batteryWarning.shouldWarn(for: reading) else { return }
        showNotice(reading.lastWarningNotice)
    }

    private func showNotice(_ notice: String?) {
        streamNoticeTask?.cancel()
        streamNotice = notice
        guard notice != nil else { return }
        streamNoticeTask = Task { [weak self] in
            try? await Task.sleep(for: CameraConstants.noticeDuration)
            guard !Task.isCancelled else { return }
            self?.streamNotice = nil
        }
    }

    private func handleFailure(_ failure: ConnectionFailure) {
        EventLog.write("connection failed: \(failure)")
        var failure = failure
        if case let .useAsTrackpad(deviceName) = failure {
            guard device.isPhone else {
                failure = .busy(deviceName: deviceName)
                return handleFailure(failure)
            }
            activeSession = nil
            connectingTargetID = nil
            useAsTrackpad()
            return
        }
        if let address = pairingFallback {
            pairingFallback = nil
            if failure == .notRecognized {
                activeSession = nil
                startPairing(endpoint: address.endpoint)
                return
            }
        }
        let pathFailed = failure != .displayUnavailable && !failure.suppressesAutoConnect
        if failure.suppressesAutoConnect {
            suppressesAutoConnect = true
        }
        if pathFailed { failuresSinceStreaming += 1 }
        let wiredKeepsFailing = pathFailed && (failure == .unreachable || failuresSinceStreaming >= NetworkConstants.failuresBeforeBonjourFallback)
        if wiredKeepsFailing, let session = activeSession, let fallbackEndpoint = session.fallbackEndpoints.first {
            EventLog.write("\(session.endpoint) failing (\(failure)), falling back to \(fallbackEndpoint)")
            failuresSinceStreaming = 0
            startSession(ActiveSession(host: session.host, endpoint: fallbackEndpoint, fallbackEndpoints: Array(session.fallbackEndpoints.dropFirst()), route: session.route))
            return
        }
        let notice = failure == .displayUnavailable ? failure.message : nil
        if case .stream = screen, failure.allowsReconnect, failure != .displayUnavailable, activeSession != nil, reconnectGaveUp() {
            EventLog.write("giving up reconnecting after \(NetworkConstants.reconnectGiveUpAfter)")
            reconnectTask?.cancel()
            reconnectTask = nil
            reconnectingSince = nil
            connectingTargetID = nil
            activeSession = nil
            hostSettings.reset()
            pipeline.stop()
            screen = .hosts
            alertOffersTrackpad = false
            alertRetryTitle = failure.retryTitle
            alertMessage = failure.message
            return
        }
        if case var .stream(status) = screen, failure.allowsReconnect, activeSession != nil {
            status.isReconnecting = true
            status.notice = notice
            screen = .stream(status)
            scheduleReconnect()
            return
        }
        if let notice, let activeSession {
            connectingTargetID = nil
            screen = .stream(StreamStatus(hostName: activeSession.host.name, isReconnecting: true, notice: notice))
            scheduleReconnect()
            return
        }
        NSLog("SidePane: connection failed %@", "\(failure)")
        connectingTargetID = nil
        activeSession = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectingSince = nil
        isCameraOn = false
        isMicOn = false
        isAudioOn = false
        clipboard.sessionEnded()
        hostSettings.reset()
        pipeline.stop()
        screen = .hosts
        if case .busy = failure {
            alertOffersTrackpad = device.isPhone
        } else {
            alertOffersTrackpad = false
        }
        alertRetryTitle = failure.retryTitle
        alertMessage = failure.message
    }

    private func reconnectGaveUp() -> Bool {
        let now = ContinuousClock.now
        guard let since = reconnectingSince else {
            reconnectingSince = now
            return false
        }
        return now - since >= NetworkConstants.reconnectGiveUpAfter
    }

    private func scheduleReconnect() {
        reconnectTask?.cancel()
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(for: NetworkConstants.reconnectDelay)
            guard !Task.isCancelled else { return }
            self?.reconnect()
        }
    }

    private func reconnect() {
        guard connection == nil, let activeSession, case .stream = screen else { return }
        isAutomaticAttempt = true
        startSession(activeSession)
    }

    private func wifiChanged() {
        let subnet = WiFiSubnet.current()
        guard subnet != wifiSubnet else { return }
        EventLog.write("wifi subnet changed")
        wifiSubnet = subnet
        discovered = []
        browser.stop()
        browser.start()
        rebuildTargets()
    }

    private func rebuildTargets() {
        #if DEBUG
        if let directory = LaunchOptions.mockHostListDirectory {
            targets = Array(MockHostList.targets(artworkDirectory: directory).prefix(LaunchOptions.mockHostCount ?? .max))
            return
        }
        #endif
        let matched = discovered.map { host in
            (host, store.host(withFingerprint: host.fingerprint) ?? (host.fingerprint == nil ? store.hosts.first { $0.name == host.name } : nil))
        }
        let discoveredTargets = matched.map { host, savedHost in
            HostTarget(
                id: "bonjour:\(host.name)",
                name: savedHost?.name ?? host.name,
                endpoint: host.endpoint,
                origin: .localNetwork,
                savedHost: savedHost,
                wiredEndpoint: host.wiredEndpoint(reachableFrom: wifiSubnet),
                tailscaleEndpoint: savedHost.flatMap { store.tailscaleAddress(for: $0.fingerprint) }?.endpoint,
                modelName: host.modelName ?? savedHost.flatMap { store.modelName(for: $0.fingerprint) },
                artwork: savedHost.flatMap { store.artwork(for: $0.fingerprint) }
            )
        }
        let discoveredFingerprints = Set(matched.compactMap { $0.1?.fingerprint })
        let savedTargets = store.hosts
            .filter { !discoveredFingerprints.contains($0.fingerprint) }
            .compactMap { host -> HostTarget? in
                guard let address = store.tailscaleAddress(for: host.fingerprint) ?? store.lastAddress(for: host.fingerprint) else { return nil }
                return HostTarget(
                    id: "saved:\(host.fingerprint)",
                    name: host.name,
                    endpoint: address.endpoint,
                    origin: address.isTailscale ? .tailscale : .localNetwork,
                    savedHost: host,
                    modelName: store.modelName(for: host.fingerprint),
                    artwork: store.artwork(for: host.fingerprint),
                    isAvailable: address.isTailscale
                )
            }
        targets = discoveredTargets + savedTargets.sorted { $0.name < $1.name }
    }
}
