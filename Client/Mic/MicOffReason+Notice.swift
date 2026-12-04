import SidePaneKit

extension MicOffReason {
    @MainActor
    var notice: String? {
        switch self {
        case .blackHoleMissing: "Instale o BlackHole no Mac para usar o microfone do \(ClientDevice.current.name)."
        case .outputFailed: "O Mac não conseguiu usar o microfone do \(ClientDevice.current.name)."
        case .stopped: nil
        }
    }
}
