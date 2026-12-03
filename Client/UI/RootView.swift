import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    @State private var isAddingAddress = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: UIConstants.hostListSectionSpacing) {
                header
                if model.targets.isEmpty {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Procurando Macs nesta rede…")
                            .foregroundStyle(.secondary)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: UIConstants.hostCardMinWidth), spacing: UIConstants.hostListSpacing, alignment: .top)], spacing: UIConstants.hostListSpacing) {
                    ForEach(model.targets) { target in
                        HostCard(
                            target: target,
                            isConnecting: model.connectingTargetID == target.id,
                            onConnect: { model.connect(target) },
                            onForget: { model.forget(target) }
                        )
                    }
                }
                settings
            }
            .padding(.horizontal, UIConstants.hostListHorizontalPadding)
            .padding(.vertical, UIConstants.hostListVerticalPadding)
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $isAddingAddress) {
            AddAddressView { address in model.connect(to: address) }
        }
        .alert(
            "Não deu para conectar",
            isPresented: Binding(get: { model.alertMessage != nil }, set: { if !$0 { model.alertMessage = nil } }),
            presenting: model.alertMessage
        ) { _ in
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
        }
    }

    private var settings: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: UIConstants.settingsMinWidth), spacing: UIConstants.hostListSpacing, alignment: .top)], spacing: UIConstants.hostListSpacing) {
            Button {
                isAddingAddress = true
            } label: {
                Text("Adicionar endereço…")
                    .frame(maxWidth: .infinity, minHeight: UIConstants.settingsRowHeight, alignment: .leading)
                    .padding(.horizontal)
                    .contentShape(Rectangle())
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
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
}
