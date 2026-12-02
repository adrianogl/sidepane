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
