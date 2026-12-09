import SwiftUI

struct PanelToggleRow: View {
    let title: String
    let isOn: Bool
    var showsLevel = false
    let action: () -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in action() })) {
            HStack(spacing: UIConstants.micPillSpacing) {
                Text(title)
                    .font(.system(size: UIConstants.panelRowFontSize))
                if showsLevel {
                    MicLevelBars()
                }
            }
        }
        .tint(Color(uiColor: UIColor(hex: UIConstants.accentHex)))
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: UIConstants.settingsRowHeight)
    }
}
