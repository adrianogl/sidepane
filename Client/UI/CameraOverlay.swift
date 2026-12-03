import SwiftUI

struct CameraOverlay: View {
    let showsButton: Bool
    let isCameraOn: Bool
    let notice: String?
    let onToggle: () -> Void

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
            if showsButton {
                Button(
                    isCameraOn ? "Desligar câmera" : "Ligar câmera",
                    systemImage: isCameraOn ? "video.slash.fill" : "video.fill",
                    action: onToggle
                )
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(isCameraOn ? .red : .accentColor)
                .padding(UIConstants.cameraButtonMargin)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}
