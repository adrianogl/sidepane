import SwiftUI

struct StreamOverlay: View {
    let showsButtons: Bool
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
                ViewThatFits(in: .horizontal) {
                    buttons
                        .labelStyle(.titleAndIcon)
                    buttons
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .padding(UIConstants.cameraButtonMargin)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private var buttons: some View {
        HStack(spacing: UIConstants.streamButtonSpacing) {
            if device.supportsMoreSpace {
                Button(
                    prefersMoreSpace ? "Tamanho padrão" : "Mais espaço",
                    systemImage: prefersMoreSpace ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                    action: onToggleMoreSpace
                )
                .tint(.accentColor)
            }
            if !device.isPhone {
                Button(
                    locksLandscape ? "Girar com o iPad" : "Fixar paisagem",
                    systemImage: locksLandscape ? "rotate.right" : "lock.rotation",
                    action: onToggleLandscapeLock
                )
                .tint(.accentColor)
            }
            Button(
                isAudioOn ? "Desligar som" : "Ligar som",
                systemImage: isAudioOn ? "speaker.slash.fill" : "speaker.wave.2.fill",
                action: onToggleAudio
            )
            .tint(isAudioOn ? .red : .accentColor)
            Button(
                isMicOn ? "Desligar microfone" : "Ligar microfone",
                systemImage: isMicOn ? "mic.slash.fill" : "mic.fill",
                action: onToggleMic
            )
            .tint(isMicOn ? .red : .accentColor)
            Button(
                isCameraOn ? "Desligar câmera" : "Ligar câmera",
                systemImage: isCameraOn ? "video.slash.fill" : "video.fill",
                action: onToggleCamera
            )
            .tint(isCameraOn ? .red : .accentColor)
        }
        .fixedSize()
    }
}
