import SidePaneKit
import SwiftUI

extension StreamPanel {
    func macSettingsRows(_ settings: HostSettings) -> some View {
        VStack(spacing: 0) {
            subtitledToggleRow("Desligar monitores do Mac", subtitle: "Só durante a sessão", isOn: settings.silencesDisplays) {
                model.changeHostSetting(.silencesDisplays(!settings.silencesDisplays))
            }
            separator
            toggleRow("Área de transferência compartilhada", isOn: settings.sharesClipboard) {
                model.changeHostSetting(.sharesClipboard(!settings.sharesClipboard))
            }
            separator
            qualityRow(settings.quality)
            separator
            macAppsRow
            separator
            ForgetDevicesRow(otherDeviceNames: settings.otherDeviceNames, deviceName: model.device.name, onForget: model.forgetOtherDevices)
        }
    }

    private func subtitledToggleRow(_ title: String, subtitle: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in action() })) {
            VStack(alignment: .leading, spacing: MacSettingsUIConstants.rowTitleSpacing) {
                Text(title)
                    .font(.system(size: UIConstants.panelRowFontSize))
                Text(subtitle)
                    .font(.system(size: UIConstants.panelCaptionSize))
                    .foregroundStyle(secondary)
            }
        }
        .tint(accent)
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: MacSettingsUIConstants.subtitledRowHeight)
    }

    private var macAppsRow: some View {
        Button(action: showMacApps) {
            HStack {
                Text(MacSettingsUIConstants.appsRowTitle)
                    .font(.system(size: UIConstants.panelRowFontSize))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: UIConstants.panelCaptionSize, weight: .semibold))
                    .foregroundStyle(secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: UIConstants.settingsRowHeight)
    }

    private func qualityRow(_ quality: VideoQualityMode) -> some View {
        VStack(alignment: .leading, spacing: MacSettingsUIConstants.qualitySpacing) {
            Text("Qualidade do vídeo")
                .font(.system(size: UIConstants.panelRowFontSize))
            Picker("Qualidade do vídeo", selection: Binding(get: { quality }, set: { model.changeHostSetting(.quality($0)) })) {
                ForEach(VideoQualityMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(quality.note(current: performance.hostStats))
                .font(.system(size: UIConstants.panelCaptionSize))
                .foregroundStyle(secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .padding(.vertical, MacSettingsUIConstants.qualityVerticalPadding)
    }
}
