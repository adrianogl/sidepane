enum HostStatus {
    case off
    case waiting
    case connected(deviceName: String, framesPerSecond: Int?)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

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
        case .waiting: "Aguardando o iPad ou o iPhone"
        case let .connected(deviceName, framesPerSecond?): "Conectado a \(deviceName) · \(framesPerSecond) fps"
        case let .connected(deviceName, nil): "Conectado a \(deviceName)"
        }
    }
}
