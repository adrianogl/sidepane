import SwiftUI

struct StreamView: View {
    let status: StreamStatus
    @ObservedObject var model: AppModel
    @ObservedObject var telemetry: TelemetryModel

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            ZStack {
                DisplayView(view: model.displayView)
                TouchInputOverlay(view: model.touchInputView)
            }
            .ignoresSafeArea()
            ThreeFingerTap(
                isSuppressed: { model.touchInputView.didSwipeWithThreeFingers || model.touchInputView.isTwoFingerGestureActive },
                onHold: {
                    telemetry.toggle()
                    model.touchInputView.ignoreUntilLift()
                }
            ) { telemetry.toggle() }
            if model.trackpadMode == .floating, !telemetry.isVisible, !status.isReconnecting {
                FloatingTrackpad(model: model)
            }
            StreamOverlay(
                hostName: status.hostName,
                showsPanel: telemetry.isVisible && !status.isReconnecting,
                notice: model.streamNotice,
                model: model,
                telemetry: telemetry
            )
            .ignoresSafeArea(.keyboard)
            if status.isReconnecting {
                ReconnectingOverlay(hostName: status.hostName, notice: status.notice, onDisconnect: { model.disconnect() })
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
