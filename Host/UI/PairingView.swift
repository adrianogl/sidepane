import SwiftUI

struct PairingView: View {
    let state: HostState
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: HostUIConstants.pairingContentSpacing) {
            content
        }
        .padding(HostUIConstants.pairingContentPadding)
        .frame(width: HostUIConstants.pairingWindowWidth)
        .onChange(of: state.pairing == nil) { _, isClosed in
            guard isClosed else { return }
            dismissWindow(id: HostUIConstants.pairingWindowID)
        }
        .onDisappear { state.cancelPairing() }
    }

    @ViewBuilder
    private var content: some View {
        switch state.pairing {
        case .confirming(let code, let deviceName):
            codeView(code: code, caption: "Confira se o \(deviceName) mostra o mesmo código.")
            HStack {
                Button("Cancelar") { state.cancelPairing() }
                    .keyboardShortcut(.cancelAction)
                Button("Parear") { state.confirmPairing() }
                    .keyboardShortcut(.defaultAction)
            }
        case .waitingForDeviceConfirmation(let code, let deviceName):
            codeView(code: code, caption: "Toque em Parear no \(deviceName).")
            Button("Cancelar") { state.cancelPairing() }
                .keyboardShortcut(.cancelAction)
        case .waitingForDevice, nil:
            Text("Abra o SidePane no iPad ou no iPhone e escolha este Mac")
                .font(.headline)
                .multilineTextAlignment(.center)
            ProgressView()
                .controlSize(.small)
            Button("Cancelar") { state.cancelPairing() }
                .keyboardShortcut(.cancelAction)
        }
    }

    private func codeView(code: String, caption: String) -> some View {
        VStack(spacing: HostUIConstants.pairingContentSpacing) {
            Text("Confira o código")
                .font(.headline)
            Text(code)
                .font(.system(size: HostUIConstants.pairingCodeFontSize, weight: .semibold, design: .monospaced))
                .tracking(HostUIConstants.pairingCodeTracking)
                .foregroundStyle(.tint)
                .textSelection(.disabled)
            Text(caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}
