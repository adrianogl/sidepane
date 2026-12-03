import SwiftUI

enum HostChipStyle {
    case neutral
    case accent
    case warning

    var foreground: Color {
        switch self {
        case .neutral: Color(.secondaryLabel)
        case .accent: .accentColor
        case .warning: Color(.systemOrange)
        }
    }

    var background: Color {
        switch self {
        case .neutral: Color(.tertiarySystemFill)
        case .accent: Color.accentColor.opacity(UIConstants.chipTintOpacity)
        case .warning: Color(.systemOrange).opacity(UIConstants.chipTintOpacity)
        }
    }
}
