import SwiftUI

struct PanelSection<Content: View>: View {
    let title: String
    var footer: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: UIConstants.panelSectionSpacing) {
            label(title)
            VStack(spacing: 0) {
                content
            }
            .clipShape(RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
            .background(.white.opacity(UIConstants.panelGroupOpacity), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
            if let footer {
                label(footer)
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: UIConstants.panelCaptionSize))
            .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex)))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, UIConstants.panelSectionLabelInset)
    }
}
