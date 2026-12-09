import SidePaneKit
import SwiftUI

extension PerformanceStage {
    var chartColor: Color {
        switch self {
        case .mac: Color(uiColor: UIColor(hex: PerformanceUIConstants.macLayerHex))
        case .network: Color(uiColor: UIColor(hex: PerformanceUIConstants.networkLayerHex))
        case .device: Color(uiColor: UIColor(hex: PerformanceUIConstants.deviceLayerHex))
        }
    }
}
