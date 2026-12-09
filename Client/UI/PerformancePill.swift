import SidePaneKit
import SwiftUI

struct PerformancePill: View {
    let alert: PerformanceAlert
    var macCause: MacPerformanceCause?

    var body: some View {
        HStack(spacing: UIConstants.micPillSpacing) {
            Circle()
                .fill(alert.level.color)
                .frame(width: ConnectionHealthConstants.dotSize, height: ConnectionHealthConstants.dotSize)
            Text(alert.stage == .mac ? (macCause ?? .encoder).alertTitle : alert.stage.alertTitle)
                .font(.system(size: UIConstants.micPillFontSize, weight: .medium))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, UIConstants.micPillHorizontalPadding)
        .padding(.vertical, UIConstants.micPillVerticalPadding)
        .background(Capsule().fill(.black.opacity(UIConstants.micPillOpacity)))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}
