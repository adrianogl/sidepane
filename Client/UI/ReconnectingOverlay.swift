import SwiftUI

struct ReconnectingOverlay: View {
    let hostName: String
    let notice: String?
    let onDisconnect: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(UIConstants.reconnectingOverlayOpacity)
                .ignoresSafeArea()
            VStack(spacing: UIConstants.reconnectingSpacing) {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                Text("Reconectando ao \(hostName)")
                    .font(.title3)
                    .foregroundStyle(.white)
                if let notice {
                    Text(notice)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(UIConstants.reconnectingNoticeOpacity))
                }
                Button("Desconectar", action: onDisconnect)
                    .buttonStyle(.bordered)
                    .tint(.white)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}
