import SwiftUI

extension BatteryAlert {
    var color: Color {
        switch self {
        case .low: Color(uiColor: UIColor(hex: ConnectionHealthConstants.warningHex))
        case .critical: Color(uiColor: UIColor(hex: ConnectionHealthConstants.criticalHex))
        }
    }
}
