import SidePaneKit

extension VideoQualityMode {
    var title: String {
        switch self {
        case .auto: "Automática"
        case .smooth: "Fluidez"
        case .sharp: "Nitidez"
        }
    }

    func note(current: HostStreamStats?) -> String {
        switch self {
        case .auto:
            guard let current, current.targetBitRate > 0 else { return "Ajusta sozinho conforme a rede." }
            let megabits = Int((Double(current.targetBitRate) / MacSettingsUIConstants.bitsPerMegabit).rounded())
            return "Ajusta sozinho conforme a rede. Hoje: \(current.targetFrameRate) fps, \(megabits) Mbps."
        case .smooth:
            return "Mantém 60 fps e usa no máximo 15 Mbps. Bom para Wi-Fi fraco."
        case .sharp:
            return "Mantém a imagem nítida (25 a 40 Mbps) e aceita cair para 30 fps."
        }
    }
}
