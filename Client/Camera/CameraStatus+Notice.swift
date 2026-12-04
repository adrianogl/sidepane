import SidePaneKit

extension CameraStatus {
    @MainActor
    var notice: String? {
        switch self {
        case .denied: "O SidePane não tem permissão para usar a câmera. Libere em Ajustes › Privacidade e Segurança › Câmera."
        case .unavailable: "Não deu para ligar a câmera do \(ClientDevice.current.name)."
        case .off, .requested, .on: nil
        }
    }
}
