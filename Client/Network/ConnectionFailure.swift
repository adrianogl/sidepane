enum ConnectionFailure: Error, Equatable {
    case unreachable
    case dropped
    case videoUnavailable
    case displayUnavailable
    case notRecognized
    case pairingUnavailable
    case pairingRejected
    case pairingExpired
    case pairingFailed
    case protocolError
    case replaced
    case busy(deviceName: String)
    case useAsTrackpad(deviceName: String)
    case trackpadEnded

    @MainActor
    var message: String {
        let device = ClientDevice.current.name
        return switch self {
        case .unreachable: "O Mac não respondeu. Veja se o SidePane está aberto nele."
        case .dropped: "A conexão com o Mac caiu. Tente de novo."
        case .videoUnavailable: "O \(device) não conseguiu receber o vídeo. Tente de novo."
        case .displayUnavailable: "A tela extra está desligada. No Mac, escolha Ligar tela extra no SidePane."
        case .notRecognized: "O Mac não reconheceu este \(device). Escolha Parear iPad ou iPhone no SidePane do Mac e tente de novo."
        case .pairingUnavailable: "O Mac não está pareando agora. Escolha Parear iPad ou iPhone no SidePane do Mac e tente de novo."
        case .pairingRejected: "O pareamento foi cancelado no Mac."
        case .pairingExpired: "O tempo para parear acabou. Tente de novo."
        case .pairingFailed: "Não deu para parear com esse Mac. Tente de novo."
        case .protocolError: "O Mac respondeu de um jeito inesperado. Atualize o SidePane no Mac e no \(device)."
        case .replaced: "O Mac passou a mostrar a tela em outro aparelho."
        case let .busy(deviceName) where !NetworkConstants.knownDeviceNames.contains(deviceName): "O Mac está mostrando a tela em outro aparelho."
        case let .busy(deviceName): "O Mac está mostrando a tela no \(deviceName)."
        case let .useAsTrackpad(deviceName): "O \(deviceName) pediu este \(device) como trackpad."
        case .trackpadEnded: "O trackpad foi desligado no iPad."
        }
    }

    var retryTitle: String {
        switch self {
        case .busy: "Usar aqui"
        default: "Tentar de novo"
        }
    }

    var suppressesAutoConnect: Bool {
        switch self {
        case .replaced, .busy, .useAsTrackpad, .trackpadEnded: true
        default: false
        }
    }

    var allowsReconnect: Bool {
        switch self {
        case .unreachable, .dropped, .videoUnavailable, .displayUnavailable: true
        default: false
        }
    }
}
