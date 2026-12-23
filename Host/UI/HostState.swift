import AppKit
import CoreGraphics
import Foundation
import Observation
import SidePaneKit

@Observable
final class HostState {
    var status: HostStatus = .off
    var lastError: String?
    private(set) var pairing: PairingPrompt?
    private(set) var virtualDisplay: VirtualDisplay?
    private(set) var isCameraOn = false
    private(set) var isAudioOn = false
    private(set) var audioWarning: String?
    private(set) var isMicOn = false
    private(set) var isBlackHoleInstalled: Bool
    private(set) var clipboardNotice: String?
    private(set) var spaceShortcutsWarning: String?
    private(set) var connectedDevice: DeviceKind?

    private var isDisplayOn: Bool { virtualDisplay != nil }
    var disablesOtherDisplays: Bool {
        didSet {
            UserDefaults.standard.set(disablesOtherDisplays, forKey: HostUIConstants.disablesOtherDisplaysDefaultsKey)
            server?.setDisplaysSilenced(disablesOtherDisplays)
            guard case .connected = status else { return }
            if disablesOtherDisplays {
                takeOverDisplays()
            } else {
                PhysicalDisplays.enableDisabled()
            }
        }
    }

    var isClipboardEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isClipboardEnabled, forKey: ClipboardConstants.enabledDefaultsKey)
            clipboard.setEnabled(isClipboardEnabled)
            server?.setClipboardEnabled(isClipboardEnabled)
        }
    }

    var qualityMode: VideoQualityMode {
        didSet {
            UserDefaults.standard.set(Int(qualityMode.rawValue), forKey: HostUIConstants.qualityModeDefaultsKey)
            server?.setQualityMode(qualityMode)
        }
    }

    @ObservationIgnored private var encodeDump: EncodeDump?
    @ObservationIgnored private var encoderBenchmark: EncoderBenchmark?
    @ObservationIgnored private var tabletProbe: TabletProbe?
    @ObservationIgnored private var terminationObserver: NSObjectProtocol?
    @ObservationIgnored private var signalSources: [DispatchSourceSignal] = []
    @ObservationIgnored private var server: HostServer?
    @ObservationIgnored private let displayWake = DisplayWake()
    @ObservationIgnored private let outputSilencer = OutputSilencer()
    @ObservationIgnored private let blackHoleMonitor = BlackHoleMonitor()
    @ObservationIgnored private var micToneTest: MicToneTest?
    @ObservationIgnored private let clipboard = HostClipboard()
    @ObservationIgnored private var pairingDeadline: DispatchWorkItem?
    @ObservationIgnored private var isSynthetic = false
    @ObservationIgnored private var autoAcceptsPairing = false
    @ObservationIgnored private var displayMode = VirtualDisplayConstants.defaultDisplay
    @ObservationIgnored private var panelMode = VirtualDisplayConstants.defaultDisplay
    @ObservationIgnored private var videoRequest = VideoSize.unspecified
    @ObservationIgnored private var createdDisplays: [DisplayPanel: VirtualDisplay] = [:]
    @ObservationIgnored private var isChangingMode = false
    @ObservationIgnored private var deferredEvents: [HostServerEvent] = []
    @ObservationIgnored private var isDisplayParked = false
    @ObservationIgnored private var parkDeadline: DispatchWorkItem?

    private var isServingVideo: Bool { isSynthetic || isDisplayOn || isDisplayParked }
    private var deviceLabel: String { connectedDevice?.displayName ?? HostUIConstants.genericDeviceName }

    var micWarning: String? {
        guard isBlackHoleInstalled else {
            return "Para usar o microfone do \(deviceLabel), instale o BlackHole: \(MicConstants.blackHoleInstallCommand)"
        }
        return isMicOn ? "Nos apps, escolha BlackHole 2ch como microfone." : nil
    }

    init() {
        let defaults = UserDefaults.standard
        disablesOtherDisplays = defaults.object(forKey: HostUIConstants.disablesOtherDisplaysDefaultsKey) as? Bool ?? true
        isClipboardEnabled = defaults.object(forKey: ClipboardConstants.enabledDefaultsKey) as? Bool ?? true
        qualityMode = UInt8(exactly: defaults.integer(forKey: HostUIConstants.qualityModeDefaultsKey)).flatMap(VideoQualityMode.init(rawValue:)) ?? .auto
        displayMode = Self.storedDisplayMode(defaults) ?? VirtualDisplayConstants.defaultDisplay
        panelMode = displayMode
        isBlackHoleInstalled = blackHoleMonitor.isInstalled
        PhysicalDisplays.enableDisabled()
        let outputSilencer = outputSilencer
        outputSilencer.restore()
        outputSilencer.onDefaultOutputChange = { [weak self] result in self?.showSilenceResult(result) }
        terminationObserver = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in
            PhysicalDisplays.enableDisabled()
            MainDisplay.restore()
            outputSilencer.restore()
        }
        signalSources = HostUIConstants.restoringSignals.map { signalNumber in
            signal(signalNumber, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .main)
            source.setEventHandler {
                PhysicalDisplays.enableDisabled()
                MainDisplay.restore()
                outputSilencer.restore()
                exit(0)
            }
            source.resume()
            return source
        }
        if let reportPath = defaults.string(forKey: HostUIConstants.encoderBenchmarkArgument) {
            let benchmark = EncoderBenchmark()
            encoderBenchmark = benchmark
            benchmark.run(width: 2732, height: 2048, seconds: 6, report: URL(fileURLWithPath: reportPath))
            return
        }
        if let dumpPath = defaults.string(forKey: "dumpPath"), let reportPath = defaults.string(forKey: "dumpReport") {
            let dump = EncodeDump(path: dumpPath)
            encodeDump = dump
            dump.run(displayID: CGDirectDisplayID(defaults.integer(forKey: "dumpDisplayID")), seconds: max(1, defaults.double(forKey: "dumpSeconds")), report: URL(fileURLWithPath: reportPath))
            return
        }
        if defaults.bool(forKey: HostUIConstants.tabletProbeArgument) {
            let probe = TabletProbe()
            tabletProbe = probe
            probe.start()
            return
        }
        if defaults.bool(forKey: MicConstants.toneTestArgument) {
            let toneTest = MicToneTest()
            micToneTest = toneTest
            do {
                try toneTest.start()
            } catch {
                NSLog("SidePane: mic tone test failed: %@", String(describing: error))
            }
            return
        }
        if let path = defaults.string(forKey: "selfTestOutput") {
            VirtualDisplaySelfTest.run(output: URL(fileURLWithPath: path))
            return
        }
        showSpaceShortcutsWarning(!SymbolicHotKeys.areSpaceShortcutsEnabled())
        startBlackHoleMonitor()
        #if DEBUG
        autoAcceptsPairing = defaults.bool(forKey: HostUIConstants.autoAcceptPairingArgument)
        #endif
        startServer()
        startClipboard()
        if defaults.bool(forKey: HostUIConstants.syntheticArgument) {
            startSynthetic()
        } else {
            startParked()
        }
        if defaults.bool(forKey: HostUIConstants.pairingWindowOpenArgument) {
            openPairing()
        }
    }

    private func startParked() {
        isDisplayParked = true
        server?.parkDisplay()
        refreshStatus()
    }

    private func startDisplay(closing reason: ByeReason) {
        guard virtualDisplay == nil else { return }
        let panel = DisplayPanel(panelMode)
        let display: VirtualDisplay
        do {
            display = try activeDisplay(for: panel)
        } catch {
            lastError = "Não deu para criar a tela extra."
            NSLog("SidePane: virtual display failed: %@", String(describing: error))
            releaseDisplays()
            if !isSynthetic {
                server?.setInputDisplay(nil)
                server?.setPipeline(nil, display: nil)
            }
            refreshStatus()
            return
        }
        virtualDisplay = display
        do {
            try applyMode(displayMode, to: display)
        } catch {
            NSLog("SidePane: virtual display %u mode change failed: %@", display.displayID, String(describing: error))
        }
        lastError = nil
        NSLog(
            "SidePane: virtual display ready id=%u size=%dx%d scale=%d",
            display.displayID, display.mode.pixelWidth, display.mode.pixelHeight, display.mode.scale
        )
        refreshStatus()
        guard !isSynthetic else { return }
        server?.setInputDisplay(display.displayID)
        let video = display.mode.videoSize(requested: videoRequest)
        let capturer = DisplayCapturer(displayID: display.displayID, pixelWidth: Int(video.width), pixelHeight: Int(video.height))
        installPipeline(source: capturer, display: display.mode, closing: reason)
        if case .connected = status {
            takeOverDisplays()
        }
    }

    func openPairing() {
        guard pairing == nil else { return }
        pairing = .waitingForDevice
        server?.setPairingWindowOpen(true)
        let deadline = DispatchWorkItem { [weak self] in self?.closePairing() }
        pairingDeadline = deadline
        DispatchQueue.main.asyncAfter(deadline: .now() + HostUIConstants.pairingWindowSeconds, execute: deadline)
    }

    func confirmPairing() {
        guard case let .confirming(code, deviceName) = pairing else { return }
        pairing = .waitingForDeviceConfirmation(code: code, deviceName: deviceName)
        server?.confirmPairing(true)
    }

    func cancelPairing() {
        guard pairing != nil else { return }
        server?.confirmPairing(false)
        closePairing()
    }

    func forgetPairedDevices() {
        server?.forgetPairedDevices()
    }

    func startCamera() {
        server?.setCameraEnabled(true)
    }

    func stopCamera() {
        server?.setCameraEnabled(false)
        closeCamera()
    }

    func setAudioEnabled(_ enabled: Bool) {
        server?.setAudioEnabled(enabled)
    }

    func startMic() {
        server?.setMicEnabled(true)
    }

    func stopMic() {
        server?.setMicEnabled(false)
        isMicOn = false
    }

    func copyBlackHoleCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(MicConstants.blackHoleInstallCommand, forType: .string)
    }

    private func startBlackHoleMonitor() {
        blackHoleMonitor.onChange = { [weak self] installed in
            guard let self else { return }
            isBlackHoleInstalled = installed
            guard !installed else { return }
            server?.blackHoleRemoved()
        }
        blackHoleMonitor.start()
        isBlackHoleInstalled = blackHoleMonitor.isInstalled
    }

    private func closePairing() {
        guard pairing != nil else { return }
        pairing = nil
        pairingDeadline?.cancel()
        pairingDeadline = nil
        server?.setPairingWindowOpen(false)
    }

    private func startServer() {
        let keychain = KeychainStore(service: PairingStoreConstants.keychainService)
        let identity: HostIdentity
        do {
            identity = try HostIdentity.loadOrCreate(from: keychain)
        } catch {
            lastError = "Não deu para guardar a chave do SidePane no Keychain."
            NSLog("SidePane: host identity failed: %@", String(describing: error))
            return
        }
        let hostName = Host.current().localizedName ?? "Mac"
        let server = HostServer(
            identity: identity,
            devices: PairedDeviceStore(keychain: keychain),
            hostName: hostName
        ) { [weak self] event in
            DispatchQueue.main.async { self?.handle(event) }
        }
        self.server = server
        server.setDisplaysSilenced(disablesOtherDisplays)
        server.setQualityMode(qualityMode)
        server.start()
    }

    private func startClipboard() {
        clipboard.onSend = { [weak self] item in self?.server?.sendClipboard(item) }
        clipboard.onNotice = { [weak self] notice in self?.clipboardNotice = notice }
        clipboard.setEnabled(isClipboardEnabled)
        server?.setClipboardEnabled(isClipboardEnabled)
    }

    private func startSynthetic(closing reason: ByeReason = .closing) {
        isSynthetic = true
        let video = displayMode.videoSize(requested: videoRequest)
        let source = SyntheticFrameSource(pixelWidth: Int(video.width), pixelHeight: Int(video.height))
        NSLog("SidePane: synthetic source created size=%dx%d", source.pixelWidth, source.pixelHeight)
        installPipeline(source: source, display: displayMode, closing: reason)
        refreshStatus()
    }

    private func installPipeline(source: VideoSource, display: ClientDisplay, closing reason: ByeReason) {
        guard let server else { return }
        guard let pipeline = makePipeline(source: source) else {
            server.setPipeline(nil, display: nil)
            return
        }
        server.setPipeline(pipeline, display: display, closing: reason)
    }

    private func makePipeline(source: VideoSource) -> VideoPipeline? {
        guard let server else { return nil }
        do {
            return try VideoPipeline(source: source) { [weak server] frame in
                server?.deliver(frame)
            }
        } catch {
            lastError = "Não deu para preparar o vídeo da tela extra."
            NSLog("SidePane: video pipeline failed: %@", String(describing: error))
            return nil
        }
    }

    private func resizeDisplay(to requested: ClientDisplay, video: VideoSize, replacesActive: Bool) {
        cancelParking()
        guard !isDisplayParked else {
            unparkDisplay(as: requested, video: video)
            return
        }
        let shownMode = isSynthetic ? nil : virtualDisplay?.currentMode
        let changesVideo = requested.videoSize(requested: video) != displayMode.videoSize(requested: videoRequest)
        guard requested != displayMode || (shownMode != nil && shownMode != requested) || changesVideo else {
            server?.displayUnchanged()
            return
        }
        if !isSynthetic, let virtualDisplay, virtualDisplay.supports(requested) {
            server?.suspendPipeline()
            rotate(virtualDisplay, to: requested, video: video, sequence: nil)
            return
        }
        NSLog(
            "SidePane: recreating display %dx%d -> %dx%d scale=%d",
            displayMode.pixelWidth, displayMode.pixelHeight, requested.pixelWidth, requested.pixelHeight, requested.scale
        )
        storeDisplayMode(requested, video: video)
        let reason: ByeReason = replacesActive ? .replaced : .closing
        if isSynthetic {
            startSynthetic(closing: reason)
        } else if virtualDisplay != nil {
            virtualDisplay = nil
            startDisplay(closing: reason)
        } else {
            server?.setPipeline(nil, display: nil)
        }
    }

    private func scheduleParking(endedByUser: Bool) {
        cancelParking()
        guard !endedByUser else {
            parkDisplay()
            return
        }
        let deadline = DispatchWorkItem { [weak self] in self?.parkDisplay() }
        parkDeadline = deadline
        DispatchQueue.main.asyncAfter(deadline: .now() + HostUIConstants.displayParkDelay, execute: deadline)
    }

    private func cancelParking() {
        parkDeadline?.cancel()
        parkDeadline = nil
    }

    private func parkDisplay() {
        parkDeadline = nil
        guard !isSynthetic, !isDisplayParked, virtualDisplay != nil else { return }
        if case .connected = status { return }
        isDisplayParked = true
        NSLog("SidePane: parking virtual display")
        showOnlyVirtualDisplay(nil)
        server?.setInputDisplay(nil)
        server?.parkDisplay()
    }

    private func unparkDisplay(as requested: ClientDisplay, video: VideoSize) {
        NSLog("SidePane: unparking virtual display for %dx%d@%dx", requested.pixelWidth, requested.pixelHeight, requested.scale)
        isDisplayParked = false
        displayWake.wake()
        if !PhysicalDisplays.waitUntilAwake(timeout: VirtualDisplayConstants.wakeTimeout) {
            NSLog("SidePane: displays still asleep")
        }
        storeDisplayMode(requested, video: video)
        virtualDisplay = nil
        startDisplay(closing: .closing)
    }

    private func changeDisplay(to request: DisplayChangeRequest) {
        guard let server else { return }
        let requested = request.display
        if isSynthetic {
            let video = requested.videoSize(requested: request.video)
            let source = SyntheticFrameSource(pixelWidth: Int(video.width), pixelHeight: Int(video.height))
            NSLog("SidePane: synthetic source created size=%dx%d", source.pixelWidth, source.pixelHeight)
            server.suspendPipeline()
            guard let pipeline = makePipeline(source: source) else {
                server.resumePipeline(sequence: request.sequence)
                return
            }
            storeDisplayMode(requested, video: request.video)
            server.replacePipeline(pipeline, display: requested, sequence: request.sequence)
            return
        }
        guard let virtualDisplay, virtualDisplay.supports(requested) else {
            server.resumePipeline(sequence: request.sequence)
            return
        }
        server.suspendPipeline()
        rotate(virtualDisplay, to: requested, video: request.video, sequence: request.sequence)
    }

    private func rotate(_ display: VirtualDisplay, to requested: ClientDisplay, video requestedVideo: VideoSize, sequence: UInt16?) {
        guard let server else { return }
        let previous = display.mode
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            try applyMode(requested, to: display)
        } catch {
            NSLog("SidePane: virtual display %u mode change failed: %@", display.displayID, String(describing: error))
            server.resumePipeline(sequence: sequence)
            return
        }
        let video = requested.videoSize(requested: requestedVideo)
        NSLog(
            "SidePane: virtual display ready id=%u size=%dx%d scale=%d stream=%dx%d video=%dx%d changed in %llu ms",
            display.displayID, requested.pixelWidth, requested.pixelHeight, requested.scale, requested.streamWidth, requested.streamHeight,
            video.width, video.height, (DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        )
        let capturer = DisplayCapturer(displayID: display.displayID, pixelWidth: Int(video.width), pixelHeight: Int(video.height))
        guard let pipeline = makePipeline(source: capturer) else {
            guard (try? applyMode(previous, to: display)) != nil else {
                server.setPipeline(nil, display: nil)
                return
            }
            server.resumePipeline(sequence: sequence)
            return
        }
        storeDisplayMode(requested, video: requestedVideo)
        server.replacePipeline(pipeline, display: requested, sequence: sequence)
        if case .connected = status {
            takeOverDisplays()
        }
    }

    private func applyMode(_ mode: ClientDisplay, to display: VirtualDisplay) throws {
        isChangingMode = true
        defer {
            isChangingMode = false
            let events = deferredEvents
            deferredEvents = []
            if !events.isEmpty {
                DispatchQueue.main.async { [weak self] in events.forEach { self?.handle($0) } }
            }
        }
        try display.apply(mode)
    }

    private func storeDisplayMode(_ mode: ClientDisplay, video: VideoSize) {
        displayMode = mode
        videoRequest = video
        guard virtualDisplay?.isTopOfPanel(mode) != true else { return }
        panelMode = mode
        UserDefaults.standard.set(
            [Int(mode.pixelWidth), Int(mode.pixelHeight), Int(mode.scale)],
            forKey: VirtualDisplayConstants.lastDisplayModeDefaultsKey
        )
    }

    private func activeDisplay(for panel: DisplayPanel) throws -> VirtualDisplay {
        if let cached = createdDisplays[panel] {
            showOnlyVirtualDisplay(cached.displayID)
            if PhysicalDisplays.waitUntilActive(cached.displayID, timeout: VirtualDisplayConstants.activationTimeout) {
                return cached
            }
            NSLog("SidePane: virtual display %u inactive, recreating", cached.displayID)
            createdDisplays[panel] = nil
        }
        let display = try VirtualDisplay.make(mode: panelMode)
        createdDisplays[panel] = display
        showOnlyVirtualDisplay(display.displayID)
        return display
    }

    private func showOnlyVirtualDisplay(_ shownID: CGDirectDisplayID?) {
        for displayID in createdDisplays.values.map(\.displayID) {
            let isShown = displayID == shownID
            guard isShown != PhysicalDisplays.isActive(displayID) else { continue }
            PhysicalDisplays.setEnabled(isShown, displayID)
        }
    }

    private static func storedDisplayMode(_ defaults: UserDefaults) -> ClientDisplay? {
        guard let values = defaults.array(forKey: VirtualDisplayConstants.lastDisplayModeDefaultsKey) as? [Int], values.count == 3,
              let width = UInt16(exactly: values[0]), let height = UInt16(exactly: values[1]), let scale = UInt8(exactly: values[2])
        else { return nil }
        let mode = ClientDisplay(pixelWidth: width, pixelHeight: height, scale: scale)
        return mode.isValid ? mode : nil
    }

    private func handle(_ event: HostServerEvent) {
        guard !isChangingMode else {
            deferredEvents.append(event)
            return
        }
        switch event {
        case let .pairingCode(code, deviceName):
            guard pairing != nil else { return }
            pairing = .confirming(code: code, deviceName: deviceName)
            if autoAcceptsPairing {
                confirmPairing()
            }
        case .pairingEnded(let paired):
            guard pairing != nil else { return }
            guard paired else {
                pairing = .waitingForDevice
                return
            }
            closePairing()
        case .connected(let deviceName):
            cancelParking()
            let device = DeviceKind(deviceName: deviceName)
            connectedDevice = device
            status = .connected(deviceName: device.displayName, framesPerSecond: nil)
            closeCamera()
            stopAudio()
            isMicOn = false
            clipboardNotice = nil
            clipboard.sessionStarted()
            takeOverDisplays()
        case .frameRate(let framesPerSecond):
            guard case let .connected(deviceName, _) = status else { return }
            status = .connected(deviceName: deviceName, framesPerSecond: Int(framesPerSecond.rounded()))
        case .disconnected(let endedByUser):
            connectedDevice = nil
            status = isServingVideo ? .waiting : .off
            releaseDisplays()
            closeCamera()
            stopAudio()
            isMicOn = false
            clipboardNotice = nil
            clipboard.sessionEnded()
            scheduleParking(endedByUser: endedByUser)
        case .clipboard(let item):
            clipboard.apply(item)
        case .spaceShortcuts(let enabled):
            showSpaceShortcutsWarning(!enabled)
        case .settingChanged(let change):
            applySettingChange(change)
        case let .displayRequested(requested, video, replacesActive):
            resizeDisplay(to: requested, video: video, replacesActive: replacesActive)
        case .displayChangeRequested(let request):
            #if DEBUG
            let delay = UserDefaults.standard.double(forKey: HostUIConstants.displayChangeDelayArgument)
            if delay > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.changeDisplay(to: request) }
                return
            }
            #endif
            changeDisplay(to: request)
        case .camera(let cameraStatus):
            handleCamera(cameraStatus)
        case .audio(let audioState):
            handleAudio(audioState)
        case .mic(let micState):
            handleMic(micState)
        case .listenerFailed:
            lastError = HostUIConstants.listenerFailedMessage
        case .listenerReady:
            if lastError == HostUIConstants.listenerFailedMessage {
                lastError = nil
            }
        }
    }

    private func applySettingChange(_ change: HostSettingChange) {
        switch change {
        case let .silencesDisplays(silenced):
            disablesOtherDisplays = silenced
        case let .sharesClipboard(shared):
            isClipboardEnabled = shared
        case let .quality(mode):
            qualityMode = mode
        }
    }

    private func showSpaceShortcutsWarning(_ isShown: Bool) {
        spaceShortcutsWarning = isShown
            ? "Para trocar de Space pelo iPad, ligue os atalhos do Mission Control em Ajustes do Sistema › Teclado › Atalhos de Teclado."
            : nil
    }

    private func handleCamera(_ cameraStatus: CameraStatus) {
        switch cameraStatus {
        case .on:
            isCameraOn = true
            lastError = nil
            OBSLauncher.cameraTurnedOn()
        case .requested:
            break
        case .off:
            closeCamera()
        case .denied:
            closeCamera()
            lastError = "O \(deviceLabel) não deu permissão para a câmera. Libere em Ajustes › Privacidade › Câmera no \(deviceLabel)."
        case .unavailable:
            closeCamera()
            lastError = "Não deu para ligar a câmera do \(deviceLabel)."
        }
    }

    private func handleAudio(_ audioState: HostAudioState) {
        switch audioState {
        case .on:
            isAudioOn = true
            showSilenceResult(outputSilencer.silence())
        case .off:
            stopAudio()
        case .failed:
            stopAudio()
            lastError = "Não deu para capturar o som do Mac."
        }
    }

    private func handleMic(_ micState: HostMicState) {
        switch micState {
        case .on:
            isMicOn = true
            lastError = nil
        case .off:
            isMicOn = false
        case .denied:
            isMicOn = false
            lastError = "O \(deviceLabel) não deu permissão para o microfone. Libere em Ajustes › Privacidade › Microfone no \(deviceLabel)."
        case .unavailable:
            isMicOn = false
            lastError = "Não deu para ligar o microfone do \(deviceLabel)."
        case .blackHoleMissing:
            isMicOn = false
            isBlackHoleInstalled = AudioDevices.device(withUID: MicConstants.blackHoleUID) != nil
        case .outputFailed:
            isMicOn = false
            lastError = "Não deu para tocar o microfone do \(deviceLabel) no BlackHole."
        }
    }

    private func showSilenceResult(_ result: OutputSilenceResult) {
        switch result {
        case .silenced:
            audioWarning = nil
        case .unsupported where AudioDevices.defaultOutputDevice().flatMap(AudioDevices.uid) == MicConstants.blackHoleUID:
            audioWarning = "A saída de som do Mac está no BlackHole. Escolha outra saída para o som do Mac não ir para o microfone."
        case .unsupported:
            audioWarning = "O Mac não deixa silenciar esta saída de som, então ele também toca."
        }
    }

    private func stopAudio() {
        isAudioOn = false
        audioWarning = nil
        outputSilencer.restore()
    }

    private func closeCamera() {
        isCameraOn = false
        OBSLauncher.cameraTurnedOff()
    }

    private func takeOverDisplays() {
        guard !isSynthetic, let virtualDisplay else { return }
        displayWake.hold()
        if disablesOtherDisplays {
            PhysicalDisplays.disableAll(except: virtualDisplay.displayID)
        }
        scheduleTakeOverRetries(for: virtualDisplay.displayID)
        guard MainDisplay.make(virtualDisplay.displayID) else {
            lastError = "Não deu para usar a tela do \(deviceLabel) como principal."
            return
        }
        lastError = nil
    }

    private func scheduleTakeOverRetries(for displayID: CGDirectDisplayID) {
        for delay in HostUIConstants.takeOverRetryDelays {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, case .connected = status, disablesOtherDisplays, virtualDisplay?.displayID == displayID else { return }
                PhysicalDisplays.disableAll(except: displayID)
            }
        }
    }

    private func releaseDisplays() {
        displayWake.release()
        PhysicalDisplays.enableDisabled()
        MainDisplay.restore()
    }

    private func refreshStatus() {
        if case .connected = status, isServingVideo { return }
        status = isServingVideo ? .waiting : .off
    }
}
