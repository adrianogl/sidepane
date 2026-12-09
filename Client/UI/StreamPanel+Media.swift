import SidePaneKit
import SwiftUI

extension StreamPanel {
    var micDetails: some View {
        VStack(alignment: .leading, spacing: MediaUIConstants.subRowSpacing) {
            micPicker
            if let usage = hostSettings.mediaUsage {
                ForEach(usage.micLines(deviceName: model.device.name), id: \.self) { line in
                    usageLine(line)
                }
                if usage.offersMicAsDefault {
                    useMicButton
                }
                if let note = usage.micSwitchNote {
                    usageLine(MediaUsageLine(tone: .idle, text: note))
                }
            }
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .padding(.top, MediaUIConstants.subRowTopPadding)
        .padding(.bottom, MediaUIConstants.subRowBottomPadding)
    }

    var cameraDetails: some View {
        VStack(alignment: .leading, spacing: MediaUIConstants.subRowSpacing) {
            if model.cameraLenses.count > 1 {
                Picker(MediaUIConstants.cameraPickerTitle, selection: Binding(get: { model.cameraLens }, set: { model.selectCameraLens($0) })) {
                    ForEach(model.cameraLenses) { lens in
                        Text(lens.title).tag(lens)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            usageLine(MediaUsageLine(tone: .idle, text: MediaUIConstants.cameraHint))
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .padding(.top, MediaUIConstants.subRowTopPadding)
        .padding(.bottom, MediaUIConstants.subRowBottomPadding)
    }

    private var micPicker: some View {
        HStack {
            Text(MediaUIConstants.micPickerTitle)
                .font(.system(size: UIConstants.panelRowFontSize))
            Spacer()
            Menu {
                ForEach(model.micInputs) { input in
                    Toggle(isOn: Binding(get: { input.id == model.micInput?.id }, set: { _ in model.selectMicInput(input.id) })) {
                        Text(input.name)
                        if input.isBluetooth {
                            Text(MediaUIConstants.bluetoothNote)
                        }
                    }
                }
            } label: {
                HStack(spacing: MediaUIConstants.pickerChevronSpacing) {
                    Text(model.micInput?.name ?? model.device.name)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: UIConstants.panelCaptionSize, weight: .semibold))
                }
                .font(.system(size: UIConstants.panelRowFontSize))
                .foregroundStyle(secondary)
            }
            .disabled(model.micInputs.count < 2)
        }
    }

    private var useMicButton: some View {
        Button(action: model.useMicAsMacDefault) {
            Text(String(format: MediaUIConstants.useMicButtonTitle, model.device.name))
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.accentForegroundHex)))
                .padding(.horizontal, UIConstants.panelRowInset)
                .frame(height: UIConstants.panelButtonHeight)
                .background(accent, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func usageLine(_ line: MediaUsageLine) -> some View {
        HStack(alignment: .top, spacing: MediaUIConstants.usageSpacing) {
            Circle()
                .fill(line.tone.dotColor)
                .frame(width: MediaUIConstants.dotSize, height: MediaUIConstants.dotSize)
                .padding(.top, MediaUIConstants.dotTopPadding)
                .accessibilityHidden(true)
            Text(line.text)
                .font(.system(size: UIConstants.panelCaptionSize))
                .foregroundStyle(line.tone == .warning ? Color(uiColor: UIColor(hex: UIConstants.primaryTextHex)) : secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
