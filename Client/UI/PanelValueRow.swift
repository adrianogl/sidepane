import SwiftUI

struct PanelValueRow: View {
    let title: String
    let value: String
    var showsChevron = false

    var body: some View {
        HStack(spacing: UIConstants.panelRowSpacing) {
            Text(title)
                .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.primaryTextHex)))
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 0)
            HStack(spacing: MediaUIConstants.chevronSpacing) {
                Text(value)
                    .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex)))
                    .lineLimit(1)
                    .truncationMode(.tail)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: UIConstants.panelCaptionSize, weight: .semibold))
                        .foregroundStyle(Color(uiColor: UIColor(hex: MediaUIConstants.chevronHex)))
                        .accessibilityHidden(true)
                }
            }
        }
        .font(.system(size: UIConstants.panelRowFontSize))
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: UIConstants.settingsRowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
