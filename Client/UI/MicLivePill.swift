import SwiftUI

struct MicLivePill: View {
    var body: some View {
        HStack(spacing: UIConstants.micPillSpacing) {
            MicLevelBars()
            Text(UIConstants.micLiveTitle)
                .font(.system(size: UIConstants.micPillFontSize, weight: .medium))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, UIConstants.micPillHorizontalPadding)
        .padding(.vertical, UIConstants.micPillVerticalPadding)
        .background(Capsule().fill(.black.opacity(UIConstants.micPillOpacity)))
        .allowsHitTesting(false)
    }
}
