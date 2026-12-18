import SwiftUI

struct BatteryPill: View {
    let reading: BatteryReading
    let alert: BatteryAlert

    var body: some View {
        HStack(spacing: UIConstants.micPillSpacing) {
            Image(systemName: alert == .critical ? BatteryConstants.criticalSymbol : BatteryConstants.lowSymbol)
                .foregroundStyle(alert.color)
                .accessibilityHidden(true)
            Text(reading.pillTitle)
                .foregroundStyle(.white)
        }
        .font(.system(size: UIConstants.micPillFontSize, weight: .medium))
        .padding(.horizontal, UIConstants.micPillHorizontalPadding)
        .padding(.vertical, UIConstants.micPillVerticalPadding)
        .background(Capsule().fill(.black.opacity(UIConstants.micPillOpacity)))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}
