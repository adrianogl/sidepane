import SwiftUI

struct RootView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Nenhum Mac encontrado ainda")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Escolha um Mac")
        }
    }
}
