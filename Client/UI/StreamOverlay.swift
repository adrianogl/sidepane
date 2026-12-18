import SwiftUI

struct StreamOverlay: View {
    let hostName: String
    let showsPanel: Bool
    let notice: String?
    @ObservedObject var model: AppModel
    @ObservedObject var telemetry: TelemetryModel
    @ObservedObject var performance: PerformanceModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let notice {
                Text(notice)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(UIConstants.cameraNoticePadding)
                    .frame(maxWidth: UIConstants.cameraNoticeMaxWidth)
                    .background(.black.opacity(UIConstants.hudBackgroundOpacity), in: RoundedRectangle(cornerRadius: UIConstants.cameraNoticeCornerRadius))
                    .padding(UIConstants.cameraNoticeMargin)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .allowsHitTesting(false)
            }
            if showsPanel {
                Color.black.opacity(UIConstants.panelOutsideTapOpacity)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { telemetry.setVisible(false) }
                StreamPanel(hostName: hostName, model: model, telemetry: telemetry, performance: performance, hostSettings: model.hostSettings, battery: model.battery)
                    .padding(UIConstants.panelMargin)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: UIConstants.panelAnimationDuration), value: showsPanel)
        .environment(\.colorScheme, .dark)
    }
}
