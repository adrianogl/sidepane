import SwiftUI

struct HostCard: View {
    let target: HostTarget
    let layout: HostCardLayout
    let isPrimary: Bool
    let isConnecting: Bool
    let onConnect: () -> Void
    let onForget: () -> Void
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        Group {
            switch layout {
            case .wide:
                HStack(alignment: .center, spacing: UIConstants.hostCardWideSpacing) {
                    artwork
                        .frame(
                            width: isCompactHeight ? UIConstants.hostArtworkCompactWideWidth : UIConstants.hostArtworkWideWidth,
                            height: isCompactHeight ? UIConstants.hostArtworkCompactWideHeight : UIConstants.hostArtworkWideHeight
                        )
                    details
                }
            case .compact:
                VStack(alignment: .leading, spacing: UIConstants.hostCardSpacing) {
                    artwork
                        .frame(height: UIConstants.hostArtworkHeight)
                    details
                }
            }
        }
        .padding(UIConstants.hostCardPadding)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: UIConstants.hostCardCornerRadius, style: .continuous))
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: UIConstants.hostCardSpacing) {
            header
            HStack(spacing: UIConstants.chipSpacing) {
                ForEach(Array(target.links.enumerated()), id: \.offset) { index, link in
                    HostChip(title: link.title, systemImage: link.systemImage, assetImage: link.assetImage, style: target.isPaired && target.isAvailable && index == 0 ? .selected : .neutral)
                }
            }
            Text(target.hint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: layout == .compact)
            actions
        }
    }

    private var artwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: UIConstants.hostArtworkCornerRadius, style: .continuous)
                .fill(Color(.tertiarySystemGroupedBackground))
            if let image = target.artwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(UIConstants.hostArtworkScale)
            } else {
                Image(systemName: target.fallbackSymbol)
                    .font(.system(size: UIConstants.hostArtworkSymbolSize, weight: .ultraLight))
                    .foregroundStyle(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: UIConstants.hostArtworkCornerRadius, style: .continuous))
        .saturation(target.isAvailable ? 1 : 0)
        .opacity(target.isAvailable ? 1 : UIConstants.unavailableOpacity)
        .accessibilityHidden(true)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: UIConstants.hostCardSpacing) {
            VStack(alignment: .leading, spacing: UIConstants.hostCardTitleSpacing) {
                Text(target.name)
                    .font(layout == .wide ? .title2.weight(.semibold) : .title3.weight(.semibold))
                    .foregroundStyle(target.isAvailable ? .primary : .secondary)
                    .lineLimit(1)
                Text(target.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if !target.isAvailable {
                HostChip(title: "Indisponível", systemImage: "moon.zzz", style: .neutral)
            } else if target.isPaired {
                HostChip(title: "Pareado", systemImage: "checkmark", style: .neutral)
            } else {
                HostChip(title: "Não pareado", style: .warning)
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        if target.isPaired {
            HStack(spacing: UIConstants.hostCardActionSpacing) {
                connectButton
                Menu {
                    if !target.isAvailable {
                        Button("Tentar conectar mesmo assim", systemImage: "arrow.clockwise", action: onConnect)
                    }
                    Button("Esquecer este Mac", systemImage: "trash", role: .destructive, action: onForget)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: UIConstants.hostButtonLabelHeight, height: UIConstants.hostButtonLabelHeight)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: UIConstants.hostButtonCornerRadius))
                .tint(.secondary)
                .accessibilityLabel("Mais opções de \(target.name)")
            }
        } else {
            Button(action: onConnect) { buttonLabel("Parear") }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: UIConstants.hostButtonCornerRadius))
                .disabled(isConnecting)
        }
    }

    @ViewBuilder
    private var connectButton: some View {
        if isPrimary {
            Button(action: onConnect) {
                buttonLabel("Conectar")
                    .foregroundStyle(Color(.systemBackground))
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: UIConstants.hostButtonCornerRadius))
            .disabled(isConnecting || !target.isAvailable)
        } else {
            Button(action: onConnect) { buttonLabel("Conectar") }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: UIConstants.hostButtonCornerRadius))
                .disabled(isConnecting || !target.isAvailable)
        }
    }

    private func buttonLabel(_ title: String) -> some View {
        ZStack {
            Text(title)
                .font(.headline)
                .opacity(isConnecting ? 0 : 1)
            if isConnecting {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, minHeight: UIConstants.hostButtonLabelHeight)
    }
}
