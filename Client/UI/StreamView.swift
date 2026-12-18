import SidePaneKit
import SwiftUI

struct StreamView: View {
    let status: StreamStatus
    @ObservedObject var model: AppModel
    @ObservedObject var telemetry: TelemetryModel
    @ObservedObject var performance: PerformanceModel
    @ObservedObject var battery: BatteryMonitor

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            ZStack {
                DisplayView(view: model.displayView)
                TouchInputOverlay(view: model.touchInputView)
            }
            .padding(.bottom, model.videoBottomInset)
            .ignoresSafeArea()
            ThreeFingerTap(
                isSuppressed: { model.touchInputView.didSwipeWithThreeFingers || model.touchInputView.isTwoFingerGestureActive },
                onHold: {
                    telemetry.toggle()
                    model.touchInputView.ignoreUntilLift()
                }
            ) { telemetry.toggle() }
            if model.isMicOn, !telemetry.isVisible, !status.isReconnecting {
                MicLivePill()
                    .padding(UIConstants.micPillInset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if !telemetry.isVisible, !status.isReconnecting {
                VStack(alignment: .trailing, spacing: UIConstants.micPillSpacing) {
                    if let reading = battery.reading, let alert = reading.alert {
                        BatteryPill(reading: reading, alert: alert)
                    }
                    if let alert = performance.alert {
                        PerformancePill(alert: alert, macCause: performance.hostStats.map(PerformanceDiagnosis.macCause))
                    }
                }
                .padding(PerformanceUIConstants.pillInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
            if model.trackpadMode == .floating, !telemetry.isVisible, !status.isReconnecting {
                FloatingTrackpad(model: model)
            }
            StreamOverlay(
                hostName: status.hostName,
                showsPanel: telemetry.isVisible && !status.isReconnecting,
                notice: model.streamNotice,
                model: model,
                telemetry: telemetry,
                performance: performance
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
