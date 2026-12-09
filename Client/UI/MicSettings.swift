import SidePaneKit
import SwiftUI

struct MicSettings: View {
    let deviceName: String
    let isOn: Bool
    let inputs: [MicInput]
    let input: MicInput?
    let usage: MacMediaUsage?
    let onToggle: () -> Void
    let onSelectInput: (String) -> Void
    let onUseAsDefault: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PanelToggleRow(title: String(format: MediaUIConstants.micToggleTitle, deviceName), isOn: isOn, showsLevel: isOn, action: onToggle)
            if isOn {
                PanelSeparator()
                inputMenu
                if let usage {
                    PanelSeparator()
                    PanelValueRow(title: MediaUIConstants.micUsersRowTitle, value: usage.micUsersSummary)
                    let warnings = usage.micWarnings
                    ForEach(warnings.indices, id: \.self) { index in
                        PanelSeparator()
                        MediaWarningView(
                            warning: warnings[index],
                            buttonTitle: index == warnings.count - 1 && usage.offersMicAsDefault ? String(format: MediaUIConstants.useMicButtonTitle, deviceName) : nil,
                            action: onUseAsDefault
                        )
                    }
                }
            }
        }
    }

    private var inputMenu: some View {
        Menu {
            ForEach(inputs) { item in
                Toggle(isOn: Binding(get: { item.id == input?.id }, set: { _ in onSelectInput(item.id) })) {
                    Text(item.name)
                    if item.isBluetooth {
                        Text(MediaUIConstants.bluetoothNote)
                    }
                }
            }
        } label: {
            PanelValueRow(title: MediaUIConstants.micPickerTitle, value: input?.name ?? deviceName, showsChevron: true)
        }
        .buttonStyle(.plain)
    }
}
