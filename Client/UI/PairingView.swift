import SwiftUI

struct PairingView: View {
    let prompt: PairingPrompt
    let onCancel: () -> Void
    let onAccept: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView {
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private var content: some View {
        VStack(spacing: UIConstants.pairingSpacing) {
            VStack(spacing: 8) {
                Text("Confira o código")
                    .font(.largeTitle.bold())
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Text(prompt.code)
                .font(.system(size: UIConstants.pairingCodeFontSize, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel(prompt.code.map(String.init).joined(separator: " "))
            HStack(spacing: 16) {
                Button("Cancelar", role: .cancel, action: onCancel)
                    .buttonStyle(.bordered)
                Button(action: onAccept) {
                    if prompt.isWaitingForMac {
                        ProgressView()
                    } else {
                        Text("Parear")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(prompt.isWaitingForMac)
            }
            .controlSize(.large)
        }
        .frame(maxWidth: UIConstants.pairingMaxWidth)
        .padding()
        .frame(maxWidth: .infinity)
    }

    private var subtitle: String {
        guard !prompt.isWaitingForMac else { return "Agora toque em Parear no \(prompt.hostName)." }
        return "Se o \(prompt.hostName) mostrar o mesmo código, toque em Parear."
    }
}
