import SwiftUI

struct PhoneTrackpadView: View {
    let hostName: String
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            TrackpadSurface(onInputs: model.sendTrackpad, onThreeFingerTap: { model.endTrackpad() })
                .ignoresSafeArea()
                .accessibilityLabel("Trackpad do \(hostName)")
            VStack {
                HStack(spacing: TrackpadUIConstants.selectorSpacing) {
                    Circle()
                        .fill(.green)
                        .frame(width: TrackpadUIConstants.phoneStatusDotSize, height: TrackpadUIConstants.phoneStatusDotSize)
                    Text("Trackpad do \(hostName)")
                }
                Spacer()
                Text("Toque com três dedos para sair")
            }
            .font(.system(size: TrackpadUIConstants.phoneHintFontSize))
            .foregroundStyle(.white.opacity(TrackpadUIConstants.handleOpacity))
            .padding(TrackpadUIConstants.phonePadding)
            .allowsHitTesting(false)
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
