import SwiftUI

struct HostCard: View {
    let target: HostTarget
    let layout: HostCardLayout
    let isPrimary: Bool
    let isConnecting: Bool
    let autoConnectStartedAt: Date?
    let onConnect: () -> Void
    let onForget: () -> Void
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var autoConnectProgress: CGFloat = 0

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
                primaryConnectLabel
                    .foregroundStyle(Color(.systemBackground))
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: UIConstants.hostButtonCornerRadius))
            .overlay(alignment: .leading) { autoConnectFill }
            .disabled(isConnecting || !target.isAvailable)
            .accessibilityHint(autoConnectStartedAt == nil ? "" : "Conecta sozinho em instantes. Toque fora do botão para cancelar.")
            .onChange(of: autoConnectStartedAt, initial: true) { _, startedAt in animateAutoConnect(from: startedAt) }
        } else {
            Button(action: onConnect) { buttonLabel("Conectar") }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: UIConstants.hostButtonCornerRadius))
                .disabled(isConnecting || !target.isAvailable)
        }
    }

    @ViewBuilder
    private var primaryConnectLabel: some View {
        if let startedAt = autoConnectStartedAt {
            TimelineView(.periodic(from: startedAt, by: 1)) { context in
                buttonLabel("Conectar em \(autoConnectSecondsLeft(at: context.date, startedAt: startedAt))", showsSpinner: true)
                    .monospacedDigit()
            }
        } else {
            buttonLabel("Conectar")
        }
    }

    private func autoConnectSecondsLeft(at date: Date, startedAt: Date) -> Int {
        let remaining = AppConstants.autoConnectSeconds - date.timeIntervalSince(startedAt)
        return max(Int(remaining.rounded(.up)), 1)
    }

    private var autoConnectFill: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(Color.white.opacity(UIConstants.autoConnectFillOpacity))
                .frame(width: proxy.size.width * autoConnectProgress)
        }
        .clipShape(RoundedRectangle(cornerRadius: UIConstants.hostButtonCornerRadius, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func animateAutoConnect(from startedAt: Date?) {
        let elapsed = startedAt.map { min(max(Date().timeIntervalSince($0), 0), AppConstants.autoConnectSeconds) } ?? 0
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { autoConnectProgress = elapsed / AppConstants.autoConnectSeconds }
        guard startedAt != nil else { return }
        withAnimation(.linear(duration: AppConstants.autoConnectSeconds - elapsed)) { autoConnectProgress = 1 }
    }

    private func buttonLabel(_ title: String, showsSpinner: Bool = false) -> some View {
        ZStack {
            HStack(spacing: UIConstants.hostButtonSpinnerSpacing) {
                if showsSpinner {
                    ProgressView()
                        .tint(Color(.systemBackground))
                }
                Text(title)
                    .font(.headline)
            }
            .opacity(isConnecting ? 0 : 1)
            if isConnecting {
                ProgressView()
                    .tint(isPrimary ? Color(.systemBackground) : nil)
            }
        }
        .frame(maxWidth: .infinity, minHeight: UIConstants.hostButtonLabelHeight)
    }
}
