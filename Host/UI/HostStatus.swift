enum HostStatus {
    case off
    case waiting
    case connected(deviceName: String)

    var menuBarImageName: String {
        switch self {
        case .off: "MenuBar-desligado"
        case .waiting: "MenuBar-aguardando"
        case .connected: "MenuBar-conectado"
        }
    }

    var title: String {
        switch self {
        case .off: "Tela extra desligada"
        case .waiting: "Aguardando o iPad"
        case .connected(let deviceName): "Conectado a \(deviceName)"
        }
    }
}
