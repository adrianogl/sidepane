import SwiftUI

struct StreamPanel: View {
    let hostName: String
    @ObservedObject var model: AppModel
    @ObservedObject var telemetry: TelemetryModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let accent = Color(uiColor: UIColor(hex: UIConstants.accentHex))
    private let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))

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
            ViewThatFits(in: .vertical) {
                content(fillsHeight: true)
                ScrollView {
                    content(fillsHeight: false)
                }
                .scrollIndicators(.hidden)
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
                    toggleRow("Girar com o iPad", isOn: !model.locksLandscape) { model.toggleLandscapeLock() }
                }
                if model.device.supportsMoreSpace {
                    separator
                    toggleRow("Mais espaço", isOn: model.prefersMoreSpace) { model.setPrefersMoreSpace(!model.prefersMoreSpace) }
                }
            }
            section("Áudio e vídeo") {
                toggleRow("Som do Mac no \(model.device.name)", isOn: model.isAudioOn) { model.toggleAudio() }
                separator
                toggleRow("Microfone do \(model.device.name) no Mac", isOn: model.isMicOn) { model.toggleMic() }
                separator
                toggleRow("Câmera do \(model.device.name) no Mac", isOn: model.isCameraOn) { model.toggleCamera() }
                if showsCameraPreview, let session = model.cameraPreviewSession {
                    CameraPreview(session: session)
                        .aspectRatio(UIConstants.cameraPreviewAspectRatio, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius - UIConstants.cameraPreviewInset, style: .continuous))
                        .padding([.horizontal, .bottom], UIConstants.cameraPreviewInset)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: UIConstants.cameraPreviewEnterScale, anchor: .top)))
                        .accessibilityHidden(true)
                }
            }
            .animation(.easeInOut(duration: UIConstants.panelAnimationDuration), value: showsCameraPreview)
            section("Conexão") {
                metrics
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

    private var showsCameraPreview: Bool {
        model.isCameraOn && model.cameraPreviewSession != nil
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

    private func toggleRow(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in action() })) {
            Text(title)
                .font(.system(size: UIConstants.panelRowFontSize))
        }
        .tint(accent)
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: UIConstants.settingsRowHeight)
    }

    private var separator: some View {
        Rectangle()
            .fill(.white.opacity(UIConstants.panelSeparatorOpacity))
            .frame(height: 1)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: UIConstants.panelSectionSpacing) {
            Text(title)
                .font(.system(size: UIConstants.panelCaptionSize))
                .foregroundStyle(secondary)
                .padding(.horizontal, UIConstants.panelSectionLabelInset)
            VStack(spacing: 0) {
                content()
            }
            .background(.white.opacity(UIConstants.panelGroupOpacity), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
        }
    }

    private var metrics: some View {
        let snapshot = telemetry.snapshot
        let hasSamples = snapshot.decodedFrames > 0
        let latencyMilliseconds = snapshot.total.p50.map { (Double($0) / UIConstants.nanosecondsPerMillisecond).rounded() }
        let latency = latencyMilliseconds.map { "\(Int($0)) ms" } ?? "—"
        let framesPerSecond = snapshot.framesPerSecond.rounded()
        let lossPercent = (snapshot.lossPercent * 10).rounded() / 10
        let loss = lossPercent.formatted(.number.precision(.fractionLength(1))) + "%"
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: UIConstants.panelMetricSpacing, alignment: .leading), count: UIConstants.panelMetricCount),
            alignment: .leading,
            spacing: UIConstants.panelMetricSpacing
        ) {
            metric(String(format: "%.0f", framesPerSecond), label: "fps", health: hasSamples ? .frameRate(framesPerSecond) : nil)
            metric(latency, label: "atraso", health: latencyMilliseconds.map { .latency(milliseconds: $0) })
            metric(loss, label: "perda", health: hasSamples ? .loss(percent: lossPercent) : nil)
        }
        .padding(.vertical, UIConstants.panelMetricsVerticalPadding)
        .padding(.horizontal, UIConstants.panelMetricsHorizontalPadding)
    }

    private func metric(_ value: String, label: String, health: ConnectionHealth?) -> some View {
        VStack(alignment: .leading, spacing: UIConstants.panelMetricLabelSpacing) {
            Text(value)
                .font(.system(size: UIConstants.panelMetricValueSize, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(spacing: ConnectionHealthConstants.dotSpacing) {
                if let health {
                    Circle()
                        .fill(health.color)
                        .frame(width: ConnectionHealthConstants.dotSize, height: ConnectionHealthConstants.dotSize)
                }
                Text(label)
                    .font(.system(size: UIConstants.panelMetricLabelSize))
                    .foregroundStyle(secondary)
            }
        }
    }
}
