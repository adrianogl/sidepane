import SwiftUI

enum HostChipStyle {
    case neutral
    case selected
    case warning

    var foreground: Color {
        switch self {
        case .neutral: Color(.secondaryLabel)
        case .selected: Color(.label)
        case .warning: Color(.systemOrange)
        }
    }

    var weight: Font.Weight {
        self == .selected ? .semibold : .medium
    }

    var background: Color {
        switch self {
        case .neutral: Color(.tertiarySystemFill)
        case .selected: Color(.secondarySystemFill)
        case .warning: Color(.systemOrange).opacity(UIConstants.chipTintOpacity)
        }
    }
}
