import SidePaneKit
import SwiftUI

struct AddAddressView: View {
    let onConnect: (HostAddress) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var host = ""
    @State private var port = String(SidePaneConstants.controlPort)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("IP ou nome do Tailscale", text: $host)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit(connect)
                    TextField("Porta", text: $port)
                        .keyboardType(.numberPad)
                } footer: {
                    Text("Use o endereço que aparece no Tailscale do Mac quando estiver fora de casa.")
                }
            }
            .navigationTitle("Adicionar endereço")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Conectar", action: connect)
                        .disabled(address == nil)
                }
            }
        }
    }

    private var address: HostAddress? {
        HostAddress(parsing: host, defaultPort: UInt16(port) ?? SidePaneConstants.controlPort)
    }

    private func connect() {
        guard let address else { return }
        dismiss()
        onConnect(address)
    }
}
