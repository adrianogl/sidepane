import SwiftUI

struct HostChip: View {
    let title: String
    var systemImage: String? = nil
    var assetImage: String? = nil
    let style: HostChipStyle

    var body: some View {
        HStack(spacing: UIConstants.chipIconSpacing) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
            }
            if let assetImage {
                Image(assetImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: UIConstants.chipAssetIconSize, height: UIConstants.chipAssetIconSize)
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
