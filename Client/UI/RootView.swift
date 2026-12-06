import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    @State private var isAddingAddress = false
    @State private var showsEmptyState = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: UIConstants.hostListSectionSpacing) {
                header
                hosts
                if model.device.supportsMoreSpace {
                    displaySettings
                }
                if !model.device.isPhone {
                    keyboardSettings
                }
            }
            .frame(maxWidth: UIConstants.contentMaxWidth)
            .padding(.horizontal, isCompactHeight ? UIConstants.hostListCompactHorizontalPadding : UIConstants.hostListHorizontalPadding)
            .padding(.vertical, isCompactHeight ? UIConstants.hostListCompactVerticalPadding : UIConstants.hostListVerticalPadding)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .simultaneousGesture(TapGesture().onEnded { model.cancelAutoConnect() })
        .simultaneousGesture(DragGesture(minimumDistance: UIConstants.autoConnectCancelDragDistance).onChanged { _ in model.cancelAutoConnect() })
        .task {
            try? await Task.sleep(for: UIConstants.emptyStateDelay)
            showsEmptyState = true
        }
        .onChange(of: isAddingAddress) { _, isPresented in model.setHostSheetPresented(isPresented) }
        .sheet(isPresented: $isAddingAddress) {
            AddAddressView { address in model.connect(to: address) }
        }
        .alert(
            "Não deu para conectar",
            isPresented: Binding(get: { model.alertMessage != nil }, set: { if !$0 { model.alertMessage = nil } }),
            presenting: model.alertMessage
        ) { _ in
            Button(model.alertRetryTitle) { model.retryLastConnection() }
            if model.alertOffersTrackpad {
                Button("Usar como trackpad") { model.useAsTrackpad() }
            }
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image("Logo")
                .resizable()
                .frame(width: UIConstants.logoSize, height: UIConstants.logoSize)
                .clipShape(RoundedRectangle(cornerRadius: UIConstants.logoCornerRadius, style: .continuous))
                .accessibilityHidden(true)
            Text("Escolha um Mac")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button("Adicionar endereço", systemImage: "plus") { isAddingAddress = true }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        }
    }

    @ViewBuilder
    private var hosts: some View {
        let primaryID = model.targets.first { $0.isPaired && $0.isAvailable }?.id
        if model.targets.isEmpty {
            searching
        } else if model.targets.count == 1, let target = model.targets.first {
            card(for: target, layout: .wide, isPrimary: target.id == primaryID)
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: UIConstants.hostCardMinWidth), spacing: UIConstants.hostListSpacing, alignment: .top)], spacing: UIConstants.hostListSpacing) {
                ForEach(model.targets) { target in
                    card(for: target, layout: .compact, isPrimary: target.id == primaryID)
                }
            }
        }
    }

    private func card(for target: HostTarget, layout: HostCardLayout, isPrimary: Bool) -> some View {
        HostCard(
            target: target,
            layout: layout,
            isPrimary: isPrimary,
            isConnecting: model.connectingTargetID == target.id,
            autoConnectStartedAt: model.autoConnectFingerprint != nil && target.savedHost?.fingerprint == model.autoConnectFingerprint ? model.autoConnectStartedAt : nil,
            onConnect: { model.connect(target) },
            onForget: { model.forget(target) }
        )
    }

    @ViewBuilder
    private var searching: some View {
        if showsEmptyState {
            ContentUnavailableView {
                Label("Nenhum Mac por perto", systemImage: "desktopcomputer.trianglebadge.exclamationmark")
            } description: {
                Text("Abra o SidePane no Mac e confira se os dois estão na mesma rede. Fora de casa, adicione o endereço do Mac no Tailscale.")
            } actions: {
                Button("Adicionar endereço…") { isAddingAddress = true }
                    .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, UIConstants.hostListSectionSpacing)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: UIConstants.hostCardCornerRadius, style: .continuous))
        } else {
            HStack(spacing: 12) {
                ProgressView()
                Text("Procurando Macs nesta rede…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: UIConstants.hostArtworkWideHeight)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: UIConstants.hostCardCornerRadius, style: .continuous))
        }
    }

    private var displaySettings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tela")
                .font(.headline)
                .padding(.horizontal)
            Toggle("Mais espaço", isOn: Binding(
                get: { model.prefersMoreSpace },
                set: { model.setPrefersMoreSpace($0) }
            ))
            .padding(.horizontal)
            .frame(minHeight: UIConstants.settingsRowHeight)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
            Text("O Mac usa 1434×660 pontos em vez de 956×440. Cabe mais coisa, com texto menor.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
    }

    private var keyboardSettings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Teclado")
                .font(.headline)
                .padding(.horizontal)
            Toggle("Capa com ⌘ e ⌥ trocados", isOn: $model.swapsCommandAndOption)
                .padding(.horizontal)
                .frame(minHeight: UIConstants.settingsRowHeight)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
            Text("Ligue se trocou Command e Option em Ajustes › Geral › Teclado › Teclado Físico › Teclas Modificadoras. O Mac recebe as teclas como estão impressas na capa, e o ⌘Tab passa a trocar de app no Mac.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
    }
}
