import SwiftUI

struct MediaWarningView: View {
    let warning: MediaWarning
    var buttonTitle: String?
    var action: () -> Void = {}

    var body: some View {
        HStack(alignment: .top, spacing: MediaUIConstants.warningSpacing) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: MediaUIConstants.warningIconSize, weight: .medium))
                .foregroundStyle(warningColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MediaUIConstants.warningTextSpacing) {
                Text(warning.title)
                    .font(.system(size: MediaUIConstants.warningTitleSize, weight: .semibold))
                    .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.primaryTextHex)))
                Text(warning.text)
                    .font(.system(size: MediaUIConstants.warningTextSize))
                    .foregroundStyle(Color(uiColor: UIColor(hex: MediaUIConstants.warningTextHex)))
                if let buttonTitle {
                    button(buttonTitle)
                        .padding(.top, MediaUIConstants.warningButtonTopPadding)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .padding(.vertical, MediaUIConstants.warningVerticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(warningColor.opacity(MediaUIConstants.warningBackgroundOpacity))
    }

    private var warningColor: Color {
        Color(uiColor: UIColor(hex: ConnectionHealthConstants.warningHex))
    }

    private func button(_ title: String) -> some View {
        let accent = Color(uiColor: UIColor(hex: UIConstants.accentHex))
        return Button(action: action) {
            Text(title)
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, UIConstants.panelRowInset)
                .frame(height: UIConstants.panelButtonHeight)
                .background(
                    accent.opacity(MediaUIConstants.warningButtonBackgroundOpacity),
                    in: RoundedRectangle(cornerRadius: MediaUIConstants.warningButtonCornerRadius, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }
}
