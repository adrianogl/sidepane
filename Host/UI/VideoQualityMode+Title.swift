import SidePaneKit

extension VideoQualityMode {
    var title: String {
        switch self {
        case .auto: "Automática"
        case .smooth: "Fluidez"
        case .sharp: "Nitidez"
        }
    }
}
