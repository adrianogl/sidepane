import SwiftUI

struct HostChip: View {
    let title: String
    var systemImage: String? = nil
    let style: HostChipStyle

    var body: some View {
        HStack(spacing: UIConstants.chipIconSpacing) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
            }
            Text(title)
        }
        .font(.footnote.weight(style.weight))
        .lineLimit(1)
        .foregroundStyle(style.foreground)
        .padding(.horizontal, UIConstants.chipHorizontalPadding)
        .frame(height: UIConstants.chipHeight)
        .background(style.background, in: Capsule())
    }
}
