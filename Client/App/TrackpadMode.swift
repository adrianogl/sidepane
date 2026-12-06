enum TrackpadMode: String, CaseIterable, Identifiable {
    case off
    case panel
    case floating
    case phone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: "Desligado"
        case .panel: "No painel"
        case .floating: "Flutuante"
        case .phone: "iPhone"
        }
    }

    static func available(on device: ClientDevice) -> [TrackpadMode] {
        device.isPhone ? [.off, .panel, .floating] : allCases
    }
}
