import SwiftUI

struct MenuBarView: View {
    let state: HostState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(state.status.title)
        if let lastError = state.lastError {
            Text(lastError)
        }
        Divider()
        if state.isDisplayOn {
            Button("Desligar tela extra") { state.stopDisplay() }
        } else {
            Button("Ligar tela extra") { state.startDisplay() }
        }
        Toggle("Desligar monitores com o iPad", isOn: Binding(
            get: { state.disablesOtherDisplays },
            set: { state.disablesOtherDisplays = $0 }
        ))
        Divider()
        Group {
            if state.isCameraOn {
                Button("Desligar câmera do iPad") { state.stopCamera() }
            } else {
                Button("Ligar câmera do iPad") { state.startCamera() }
            }
        }
        .disabled(!state.status.isConnected)
        Toggle("Som no iPad", isOn: Binding(
            get: { state.isAudioOn },
            set: { state.setAudioEnabled($0) }
        ))
        .disabled(!state.status.isConnected)
        if let audioWarning = state.audioWarning {
            Text(audioWarning)
        }
        Toggle("Área de transferência compartilhada", isOn: Binding(
            get: { state.isClipboardEnabled },
            set: { state.isClipboardEnabled = $0 }
        ))
        if let clipboardNotice = state.clipboardNotice {
            Text(clipboardNotice)
        }
        if let spaceShortcutsWarning = state.spaceShortcutsWarning {
            Divider()
            Text(spaceShortcutsWarning)
        }
        Divider()
        Button("Parear iPad…") {
            state.openPairing()
            openWindow(id: HostUIConstants.pairingWindowID)
            NSApplication.shared.activate()
        }
        Button("Esquecer iPads pareados") { state.forgetPairedDevices() }
        Divider()
        Button("Sair do SidePane") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
