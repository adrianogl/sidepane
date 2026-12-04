import SidePaneKit

extension MicStatus {
    @MainActor
    var notice: String? {
        switch self {
        case .denied: "O SidePane não tem permissão para usar o microfone. Libere em Ajustes › Privacidade e Segurança › Microfone."
        case .unavailable: "Não deu para ligar o microfone do \(ClientDevice.current.name)."
        case .off, .requested, .on: nil
        }
    }
}
