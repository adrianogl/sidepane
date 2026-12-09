import SwiftUI

extension MediaUsageTone {
    var dotColor: Color {
        switch self {
        case .active: Color(uiColor: UIColor(hex: ConnectionHealthConstants.goodHex))
        case .warning: Color(uiColor: UIColor(hex: ConnectionHealthConstants.warningHex))
        case .idle: .white.opacity(MediaUIConstants.idleDotOpacity)
        }
    }
}
