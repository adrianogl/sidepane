import SwiftUI

struct HostRow: View {
    let target: HostTarget
    let isConnecting: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(target.name)
                        .foregroundStyle(.primary)
                    Text(target.origin.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isConnecting {
                    ProgressView()
                }
            }
        }
        .disabled(isConnecting)
    }
}
