import SidePaneKit
import SwiftUI

struct StreamPanel: View {
    let hostName: String
    @ObservedObject var model: AppModel
    @ObservedObject var telemetry: TelemetryModel
    @ObservedObject var performance: PerformanceModel
    @ObservedObject var hostSettings: HostSettingsModel
    @ObservedObject var battery: BatteryMonitor
    @State private var isShowingMacApps = false
    @State private var macAppsSort = AppUsageSort.cpu

    let accent = Color(uiColor: UIColor(hex: UIConstants.accentHex))
    let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))

    var body: some View {
        layout
            .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.primaryTextHex)))
            .background(
                Color(uiColor: UIColor(hex: UIConstants.panelBackgroundHex)).opacity(UIConstants.panelBackgroundOpacity),
                in: RoundedRectangle(cornerRadius: UIConstants.panelCornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: UIConstants.panelCornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(UIConstants.panelBorderOpacity))
            )
            .shadow(color: .black.opacity(UIConstants.panelShadowOpacity), radius: UIConstants.panelShadowRadius, y: UIConstants.panelShadowY)
            .frame(maxWidth: UIConstants.panelWidth)
            .sheet(isPresented: $isShowingMacApps) {
                MacAppsSheet(hostSettings: hostSettings, initialSort: macAppsSort, onRefresh: model.requestMacApps, onQuit: model.quitMacApp)
            }
    }

    @ViewBuilder
    private var layout: some View {
        if model.trackpadMode == .panel {
            VStack(spacing: 0) {
                ScrollView {
                    content(fillsHeight: false)
                }
                .scrollIndicators(.hidden)
                TrackpadPad(onInputs: model.sendTrackpad)
                    .frame(height: model.device.isPhone ? TrackpadUIConstants.panelPadPhoneHeight : TrackpadUIConstants.panelPadHeight)
                    .padding(.horizontal, UIConstants.panelHorizontalPadding)
                    .padding(.bottom, UIConstants.panelHorizontalPadding)
            }
        } else {
            GeometryReader { proxy in
                ScrollView {
                    content(fillsHeight: true)
                        .frame(minHeight: proxy.size.height)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private var trackpadSelector: some View {
        VStack(alignment: .leading, spacing: TrackpadUIConstants.selectorSpacing) {
            Picker("Trackpad", selection: Binding(get: { model.trackpadMode }, set: { model.setTrackpadMode($0) })) {
                ForEach(TrackpadMode.available(on: model.device)) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if model.trackpadMode == .phone {
                Text(model.isPhoneTrackpadConnected ? "iPhone conectado como trackpad" : "Abra o SidePane no iPhone")
                    .font(.system(size: UIConstants.panelCaptionSize))
                    .foregroundStyle(secondary)
            }
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .padding(.vertical, TrackpadUIConstants.selectorVerticalPadding)
    }

    private func content(fillsHeight: Bool) -> some View {
        VStack(alignment: .leading, spacing: UIConstants.panelSpacing) {
            header
            section("Trackpad") {
                trackpadSelector
            }
            section("Tela") {
                keyboardRow
                if !model.device.isPhone {
                    separator
                    toggleRow("Capa com ⌘ e ⌥ trocados", isOn: model.swapsCommandAndOption) { model.swapsCommandAndOption.toggle() }
                    separator
                    toggleRow("Girar com o iPad", isOn: !model.locksLandscape) { model.toggleLandscapeLock() }
                }
                if model.device.supportsMoreSpace {
                    separator
                    toggleRow("Mais espaço", isOn: model.prefersMoreSpace) { model.setPrefersMoreSpace(!model.prefersMoreSpace) }
                }
            }
            section(MediaUIConstants.soundSectionTitle) {
                SoundSettings(deviceName: model.device.name, isOn: model.isAudioOn, outputName: model.audioOutputName, usage: hostSettings.mediaUsage, onToggle: model.toggleAudio)
            }
            section(MediaUIConstants.micSectionTitle) {
                MicSettings(
                    deviceName: model.device.name,
                    isOn: model.isMicOn,
                    inputs: model.micInputs,
                    input: model.micInput,
                    usage: hostSettings.mediaUsage,
                    onToggle: model.toggleMic,
                    onSelectInput: model.selectMicInput,
                    onUseAsDefault: model.useMicAsMacDefault
                )
            }
            section(MediaUIConstants.cameraSectionTitle, footer: model.isCameraOn ? MediaUIConstants.cameraHint : nil) {
                CameraSettings(
                    deviceName: model.device.name,
                    isOn: model.isCameraOn,
                    lenses: model.cameraLenses,
                    lens: model.cameraLens,
                    previewSession: model.cameraPreviewSession,
                    previewLens: model.activeCameraLens,
                    onToggle: model.toggleCamera,
                    onSelectLens: model.selectCameraLens
                )
            }
            section(MacPasswordConstants.sectionTitle, footer: MacPasswordConstants.sectionFooter) {
                MacPasswordSettings(model: model.macPassword)
            }
            if let settings = hostSettings.settings {
                section(MacSettingsUIConstants.sectionTitle) {
                    macSettingsRows(settings)
                }
            }
            if let reading = battery.reading {
                section(BatteryConstants.sectionTitle) {
                    PanelValueRow(title: model.device.name, value: reading.panelValue)
                }
            }
            section(PerformanceUIConstants.sectionTitle) {
                PerformanceSection(
                    snapshot: telemetry.snapshot,
                    history: performance.history,
                    host: performance.hostStats,
                    diagnosis: performance.diagnosis,
                    canReduceSpace: model.device.supportsMoreSpace && model.prefersMoreSpace,
                    settings: hostSettings.settings,
                    onAction: performTipAction
                )
            }
            if fillsHeight {
                Spacer(minLength: 0)
            }
            Button(role: .destructive) {
                model.disconnect()
            } label: {
                Text("Desconectar")
                    .font(.system(size: UIConstants.panelRowFontSize, weight: .semibold))
                    .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.destructiveHex)))
                    .frame(maxWidth: .infinity, minHeight: UIConstants.panelDisconnectHeight)
                    .background(
                        Color(uiColor: UIColor(hex: UIConstants.destructiveHex)).opacity(UIConstants.panelDisconnectBackgroundOpacity),
                        in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, UIConstants.panelVerticalPadding)
        .padding(.horizontal, UIConstants.panelHorizontalPadding)
    }

    func showMacApps() {
        showMacApps(sortedBy: .cpu)
    }

    private func showMacApps(sortedBy sort: AppUsageSort) {
        macAppsSort = sort
        hostSettings.clearApps()
        isShowingMacApps = true
    }

    private func performTipAction(_ action: PerformanceTipAction) {
        switch action {
        case .reduceSpace:
            model.setPrefersMoreSpace(false)
        case .showMacApps:
            showMacApps(sortedBy: performance.hostStats.map { PerformanceDiagnosis.macCause($0).appsSort } ?? .cpu)
        case let .openMacSettings(pane):
            model.openMacSettings(pane)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: UIConstants.panelHeaderSpacing) {
            HStack(spacing: UIConstants.panelHeaderSpacing) {
                Image("Logo")
                    .resizable()
                    .frame(width: UIConstants.panelLogoSize, height: UIConstants.panelLogoSize)
                    .clipShape(RoundedRectangle(cornerRadius: UIConstants.panelLogoCornerRadius, style: .continuous))
                    .accessibilityHidden(true)
                Text("SidePane")
                    .font(.system(size: UIConstants.panelRowFontSize, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                closeButton
            }
            hostArtwork
            VStack(alignment: .leading, spacing: UIConstants.panelHeaderTitleSpacing) {
                Text(hostName)
                    .font(.system(size: UIConstants.panelTitleSize, weight: .bold))
                    .lineLimit(1)
                Text(model.connectionPath?.connectedTitle ?? "Conectado")
                    .font(.system(size: UIConstants.panelCaptionSize))
                    .foregroundStyle(secondary)
            }
        }
        .padding(.horizontal, UIConstants.panelHeaderInset)
    }

    private var hostArtwork: some View {
        ZStack {
            if let image = model.connectedArtwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "desktopcomputer")
                    .font(.system(size: UIConstants.panelArtworkSymbolSize, weight: .ultraLight))
                    .foregroundStyle(secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: UIConstants.panelArtworkHeight)
        .background(.white.opacity(UIConstants.panelGroupOpacity), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }

    private var closeButton: some View {
        Button {
            telemetry.setVisible(false)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: UIConstants.panelCloseIconSize, weight: .semibold))
                .frame(width: UIConstants.panelCloseSize, height: UIConstants.panelCloseSize)
                .background(.white.opacity(UIConstants.panelCloseBackgroundOpacity), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Fechar")
    }

    private var keyboardRow: some View {
        HStack(spacing: UIConstants.panelRowSpacing) {
            Text("Teclado na tela")
                .font(.system(size: UIConstants.panelRowFontSize))
                .frame(maxWidth: .infinity, alignment: .leading)
            if model.hasHardwareKeyboard {
                Text("Use o teclado físico")
                    .font(.system(size: UIConstants.panelCaptionSize))
                    .foregroundStyle(secondary)
            } else {
                keyboardButton
            }
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: UIConstants.settingsRowHeight)
    }

    private var keyboardButton: some View {
        Button {
            model.isKeyboardOpen ? model.closeKeyboard() : model.openKeyboard()
        } label: {
            Text(model.isKeyboardOpen ? "Fechar" : "Abrir")
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.accentForegroundHex)))
                .padding(.horizontal, UIConstants.panelRowInset)
                .frame(height: UIConstants.panelButtonHeight)
                .background(accent, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    func toggleRow(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        PanelToggleRow(title: title, isOn: isOn, action: action)
    }

    var separator: some View {
        PanelSeparator()
    }

    private func section<Content: View>(_ title: String, footer: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        PanelSection(title: title, footer: footer, content: content)
    }
}
