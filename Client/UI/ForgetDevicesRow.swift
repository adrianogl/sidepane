import Foundation
import SwiftUI

struct ForgetDevicesRow: View {
    let otherDeviceNames: [String]
    let deviceName: String
    let onForget: () -> Void
    @State private var isConfirming = false
    private let accent = Color(uiColor: UIColor(hex: UIConstants.accentHex))
    private let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))
    private let destructive = Color(uiColor: UIColor(hex: UIConstants.destructiveHex))

    private var namesText: String {
        var seen = Set<String>()
        let names = otherDeviceNames.filter { seen.insert($0).inserted }
        let formatter = ListFormatter()
        formatter.locale = Locale(identifier: MacSettingsUIConstants.listLocale)
        return formatter.string(from: names) ?? names.joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MacSettingsUIConstants.confirmSpacing) {
            if otherDeviceNames.isEmpty {
                Text("Nenhum outro aparelho pareado")
                    .font(.system(size: UIConstants.panelRowFontSize))
                    .foregroundStyle(secondary)
            } else if isConfirming {
                Text("Esquecer \(namesText)? Para usar de novo, será preciso parear pelo Mac. Este \(deviceName) continua pareado.")
                    .font(.system(size: UIConstants.panelCaptionSize))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: MacSettingsUIConstants.tipButtonSpacing) {
                    Button("Esquecer", role: .destructive) {
                        isConfirming = false
                        onForget()
                    }
                    .foregroundStyle(destructive)
                    Button("Cancelar") { isConfirming = false }
                        .foregroundStyle(accent)
                }
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .buttonStyle(.bordered)
            } else {
                Button("Esquecer outros aparelhos") { isConfirming = true }
                    .font(.system(size: UIConstants.panelRowFontSize))
                    .foregroundStyle(accent)
                    .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, minHeight: UIConstants.settingsRowHeight, alignment: .leading)
        .padding(.horizontal, UIConstants.panelRowInset)
        .padding(.vertical, isConfirming ? MacSettingsUIConstants.confirmVerticalPadding : 0)
    }
}
