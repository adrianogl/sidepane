import SwiftUI

struct StreamView: View {
    let status: StreamStatus
    let displayView: VideoDisplayView
    let touchInputView: TouchInputView
    @ObservedObject var telemetry: TelemetryModel
    let isCameraOn: Bool
    let isAudioOn: Bool
    let isMicOn: Bool
    let locksLandscape: Bool
    let device: ClientDevice
    let prefersMoreSpace: Bool
    let notice: String?
    let onToggleCamera: () -> Void
    let onToggleAudio: () -> Void
    let onToggleMic: () -> Void
    let onToggleLandscapeLock: () -> Void
    let onToggleMoreSpace: () -> Void
    let onDisconnect: () -> Void

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            DisplayView(view: displayView)
                .ignoresSafeArea()
            TouchInputOverlay(view: touchInputView)
                .ignoresSafeArea()
            TelemetryHUD(telemetry: telemetry)
            ThreeFingerTap(
                isSuppressed: { touchInputView.didSwipeWithThreeFingers || touchInputView.isTwoFingerGestureActive },
                onHold: {
                    telemetry.toggle()
                    touchInputView.ignoreUntilLift()
                }
            ) { telemetry.toggle() }
            StreamOverlay(
                showsButtons: telemetry.isVisible && !status.isReconnecting,
                isCameraOn: isCameraOn,
                isAudioOn: isAudioOn,
                isMicOn: isMicOn,
                locksLandscape: locksLandscape,
                device: device,
                prefersMoreSpace: prefersMoreSpace,
                notice: notice,
                onToggleCamera: onToggleCamera,
                onToggleAudio: onToggleAudio,
                onToggleMic: onToggleMic,
                onToggleLandscapeLock: onToggleLandscapeLock,
                onToggleMoreSpace: onToggleMoreSpace
            )
            if status.isReconnecting {
                ReconnectingOverlay(hostName: status.hostName, notice: status.notice, onDisconnect: onDisconnect)
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
