import SwiftUI

struct MacPasswordSettings: View {
    @ObservedObject var model: MacPasswordModel
    @State private var draft = ""

    private let accent = Color(uiColor: UIColor(hex: UIConstants.accentHex))
    private let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))

    var body: some View {
        VStack(spacing: 0) {
            if model.hasPassword {
                row(MacPasswordConstants.typeRowTitle) {
                    capsule(MacPasswordConstants.typeButtonTitle, action: model.typeOnMac)
                }
                PanelSeparator()
                Button(MacPasswordConstants.forgetButtonTitle, role: .destructive, action: model.forget)
                    .font(.system(size: UIConstants.panelRowFontSize))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, UIConstants.panelRowInset)
                    .frame(height: UIConstants.settingsRowHeight)
            } else if model.isEditing {
                row {
                    SecureField(MacPasswordConstants.fieldPlaceholder, text: $draft)
                        .textContentType(.password)
                        .submitLabel(.done)
                        .onSubmit(save)
                } trailing: {
                    Button(MacPasswordConstants.cancelButtonTitle) { cancel() }
                        .font(.system(size: UIConstants.panelButtonFontSize))
                        .foregroundStyle(secondary)
                    capsule(MacPasswordConstants.saveButtonTitle, action: save)
                        .disabled(draft.isEmpty)
                }
            } else {
                row(MacPasswordConstants.saveRowTitle) {
                    capsule(MacPasswordConstants.saveButtonTitle) { model.isEditing = true }
                }
            }
        }
        .onDisappear { draft = "" }
    }

    private func save() {
        model.save(draft)
        draft = ""
    }

    private func cancel() {
        draft = ""
        model.isEditing = false
    }

    private func row<Trailing: View>(_ title: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        row {
            Text(title).lineLimit(1)
        } trailing: {
            trailing()
        }
    }

    private func row<Leading: View, Trailing: View>(@ViewBuilder _ leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: UIConstants.panelRowSpacing) {
            leading()
                .font(.system(size: UIConstants.panelRowFontSize))
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.horizontal, UIConstants.panelRowInset)
        .frame(height: UIConstants.settingsRowHeight)
    }

    private func capsule(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.accentForegroundHex)))
                .padding(.horizontal, UIConstants.panelRowInset)
                .frame(height: UIConstants.panelButtonHeight)
                .background(accent, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
