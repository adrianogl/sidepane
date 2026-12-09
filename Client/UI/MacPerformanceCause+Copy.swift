import SidePaneKit

extension MacPerformanceCause {
    var alertTitle: String {
        switch self {
        case .encoder: "Lento no Mac"
        case .cpu: "Mac sem CPU"
        case .memory: "Mac sem memória"
        }
    }

    var reasonTitle: String {
        switch self {
        case .encoder: "O Mac não está dando conta"
        case .cpu: "O Mac está sem CPU"
        case .memory: "O Mac está sem memória"
        }
    }

    func detail(_ host: HostStreamStats) -> String {
        switch self {
        case .encoder:
            let encode = PerformanceFormat.milliseconds(micros: host.encodeP50Micros)
            if encode > PerformanceConstants.warningEncodeMilliseconds {
                return "Cada quadro leva \(PerformanceFormat.duration(encode)) para codificar, e o Mac não chega a 60 fps."
            }
            return "O codificador do Mac está ocupado e pula \(Int(host.encoderSkipsPerSecond.rounded())) quadros por segundo."
        case .cpu:
            return "A CPU do Mac está em \(PerformanceFormat.wholePercent(host.macCPUPercent)) e sobra pouco para codificar o vídeo."
        case .memory:
            return host.memoryPressure == .critical
                ? "A memória do Mac está no limite e ele está usando swap."
                : "A memória do Mac está quase cheia e ele pode começar a usar swap."
        }
    }

    func tip(canReduceSpace: Bool) -> String {
        switch self {
        case .encoder where canReduceSpace: "Desligue \"Mais espaço\" ou feche apps pesados no Mac."
        case .encoder, .cpu: "Feche os apps que mais usam CPU no Mac."
        case .memory: "Feche os apps que mais ocupam memória no Mac."
        }
    }

    var appsSort: AppUsageSort {
        self == .memory ? .memory : .cpu
    }
}
