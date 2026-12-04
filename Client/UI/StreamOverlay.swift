import SwiftUI

struct StreamOverlay: View {
    let showsButtons: Bool
    let isCameraOn: Bool
    let isAudioOn: Bool
    let locksLandscape: Bool
    let notice: String?
    let onToggleCamera: () -> Void
    let onToggleAudio: () -> Void
    let onToggleLandscapeLock: () -> Void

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
            if showsButtons {
                HStack(spacing: UIConstants.streamButtonSpacing) {
                    Button(
                        locksLandscape ? "Girar com o iPad" : "Fixar paisagem",
                        systemImage: locksLandscape ? "rotate.right" : "lock.rotation",
                        action: onToggleLandscapeLock
                    )
                    .tint(.accentColor)
                    Button(
                        isAudioOn ? "Desligar som" : "Ligar som",
                        systemImage: isAudioOn ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        action: onToggleAudio
                    )
                    .tint(isAudioOn ? .red : .accentColor)
                    Button(
                        isCameraOn ? "Desligar câmera" : "Ligar câmera",
                        systemImage: isCameraOn ? "video.slash.fill" : "video.fill",
                        action: onToggleCamera
                    )
                    .tint(isCameraOn ? .red : .accentColor)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .padding(UIConstants.cameraButtonMargin)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}
