import SidePaneKit
import SwiftUI

extension PerformanceLevel {
    var color: Color {
        switch self {
        case .good: Color(uiColor: UIColor(hex: ConnectionHealthConstants.goodHex))
        case .warning: Color(uiColor: UIColor(hex: ConnectionHealthConstants.warningHex))
        case .critical: Color(uiColor: UIColor(hex: ConnectionHealthConstants.criticalHex))
        }
    }
}
