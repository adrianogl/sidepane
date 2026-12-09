import SidePaneKit
import SwiftUI

struct MenuBarView: View {
    let state: HostState
    @Environment(\.openWindow) private var openWindow

    private var deviceName: String {
        state.connectedDevice?.displayName ?? HostUIConstants.genericDeviceName
    }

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
        Toggle("Desligar monitores durante a sessão", isOn: Binding(
            get: { state.disablesOtherDisplays },
            set: { state.disablesOtherDisplays = $0 }
        ))
        Picker("Qualidade do vídeo", selection: Binding(
            get: { state.qualityMode },
            set: { state.qualityMode = $0 }
        )) {
            ForEach(VideoQualityMode.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        Divider()
        Group {
            if state.isCameraOn {
                Button("Desligar câmera do \(deviceName)") { state.stopCamera() }
            } else {
                Button("Ligar câmera do \(deviceName)") { state.startCamera() }
            }
        }
        .disabled(!state.status.isConnected)
        Toggle("Som no \(deviceName)", isOn: Binding(
            get: { state.isAudioOn },
            set: { state.setAudioEnabled($0) }
        ))
        .disabled(!state.status.isConnected)
        if let audioWarning = state.audioWarning {
            Text(audioWarning)
        }
        Group {
            if state.isMicOn {
                Button("Desligar microfone do \(deviceName)") { state.stopMic() }
            } else {
                Button("Ligar microfone do \(deviceName)") { state.startMic() }
            }
        }
        .disabled(!state.status.isConnected || !state.isBlackHoleInstalled)
        if let micWarning = state.micWarning {
            Text(micWarning)
        }
        if !state.isBlackHoleInstalled {
            Button("Copiar comando do BlackHole") { state.copyBlackHoleCommand() }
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
        Button("Parear iPad ou iPhone…") {
            state.openPairing()
            openWindow(id: HostUIConstants.pairingWindowID)
            NSApplication.shared.activate()
        }
        Button("Esquecer aparelhos pareados") { state.forgetPairedDevices() }
        Divider()
        Button("Sair do SidePane") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
