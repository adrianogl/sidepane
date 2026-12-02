enum ConnectionFailure: Error {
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

    var message: String {
        switch self {
        case .unreachable: "O Mac não respondeu. Veja se o SidePane está aberto nele."
        case .dropped: "A conexão com o Mac caiu. Tente de novo."
        case .videoUnavailable: "O iPad não conseguiu receber o vídeo. Tente de novo."
        case .displayUnavailable: "A tela extra está desligada. No Mac, escolha Ligar tela extra no SidePane."
        case .notRecognized: "O Mac não reconheceu este iPad. Escolha Parear iPad no SidePane do Mac e tente de novo."
        case .pairingUnavailable: "O Mac não está pareando agora. Escolha Parear iPad no SidePane do Mac e tente de novo."
        case .pairingRejected: "O pareamento foi cancelado no Mac."
        case .pairingExpired: "O tempo para parear acabou. Tente de novo."
        case .pairingFailed: "Não deu para parear com esse Mac. Tente de novo."
        case .protocolError: "O Mac respondeu de um jeito inesperado. Atualize o SidePane no Mac e no iPad."
        }
    }

    var allowsReconnect: Bool {
        switch self {
        case .unreachable, .dropped, .videoUnavailable, .displayUnavailable: true
        default: false
        }
    }
}
