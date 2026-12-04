import SwiftUI

struct MainView: View {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .onAppear { model.appeared() }
            .onChange(of: scenePhase) { _, phase in model.scenePhaseChanged(phase) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.screen {
        case .hosts:
            RootView(model: model)
        case let .pairing(prompt):
            PairingView(prompt: prompt, onCancel: { model.cancelPairing() }, onAccept: { model.acceptPairing() })
        case let .stream(status):
            StreamView(
                status: status,
                displayView: model.displayView,
                touchInputView: model.touchInputView,
                telemetry: model.telemetry,
                isCameraOn: model.isCameraOn,
                isAudioOn: model.isAudioOn,
                isMicOn: model.isMicOn,
                locksLandscape: model.locksLandscape,
                device: model.device,
                prefersMoreSpace: model.prefersMoreSpace,
                notice: model.streamNotice,
                onToggleCamera: { model.toggleCamera() },
                onToggleAudio: { model.toggleAudio() },
                onToggleMic: { model.toggleMic() },
                onToggleLandscapeLock: { model.toggleLandscapeLock() },
                onToggleMoreSpace: { model.setPrefersMoreSpace(!model.prefersMoreSpace) },
                onDisconnect: { model.disconnect() }
            )
        }
    }
}
