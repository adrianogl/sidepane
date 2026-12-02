import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel
    @State private var isAddingAddress = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if model.targets.isEmpty {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Procurando Macs nesta rede…")
                                .foregroundStyle(.secondary)
                        }
                    }
                    ForEach(model.targets) { target in
                        HostRow(target: target, isConnecting: model.connectingTargetID == target.id) {
                            model.connect(target)
                        }
                        .swipeActions {
                            if target.savedHost != nil {
                                Button("Esquecer", role: .destructive) { model.forget(target) }
                            }
                        }
                    }
                }
                Section {
                    Button("Adicionar endereço…") { isAddingAddress = true }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Escolha um Mac")
        }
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
}
