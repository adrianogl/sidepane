import SwiftUI

struct MicLevelBars: View {
    @ObservedObject var meter = MicLevelMeter.shared

    var body: some View {
        HStack(spacing: UIConstants.micBarSpacing) {
            ForEach(UIConstants.micBarShape.indices, id: \.self) { index in
                Capsule()
                    .frame(width: UIConstants.micBarWidth, height: height(for: index))
            }
        }
        .frame(height: UIConstants.micBarMaxHeight)
        .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.micLevelHex)))
        .animation(.easeOut(duration: UIConstants.micBarAnimation), value: meter.level)
        .accessibilityHidden(true)
    }

    private func height(for index: Int) -> CGFloat {
        let level = CGFloat(meter.level) * UIConstants.micBarShape[index]
        return max(UIConstants.micBarWidth, UIConstants.micBarMaxHeight * level)
    }
}
