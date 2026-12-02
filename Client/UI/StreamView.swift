import SwiftUI

struct StreamView: View {
    let status: StreamStatus
    let displayView: VideoDisplayView
    let touchInputView: TouchInputView
    @ObservedObject var telemetry: TelemetryModel
    let onDisconnect: () -> Void

    var body: some View {
        ZStack {
            Color.black
            DisplayView(view: displayView)
            TouchInputOverlay(view: touchInputView)
            TelemetryHUD(telemetry: telemetry)
            ThreeFingerTap { telemetry.toggle() }
            if status.isReconnecting {
                ReconnectingOverlay(hostName: status.hostName, notice: status.notice, onDisconnect: onDisconnect)
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
