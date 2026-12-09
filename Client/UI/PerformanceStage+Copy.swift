import SidePaneKit

extension PerformanceStage {
    var name: String {
        switch self {
        case .mac: "Mac"
        case .network: "Rede"
        case .device: "iPad"
        }
    }

    var alertTitle: String {
        switch self {
        case .mac: "Lento no Mac"
        case .network: "Lento na rede"
        case .device: "Lento no iPad"
        }
    }

    var reasonTitle: String {
        switch self {
        case .mac: "O Mac não está dando conta"
        case .network: "A rede está perdendo pacotes"
        case .device: "O iPad está atrasando a exibição"
        }
    }

    func tip(canReduceSpace: Bool, settings: HostSettings?) -> String {
        switch self {
        case .mac where canReduceSpace: "Desligue \"Mais espaço\" ou feche apps pesados no Mac."
        case .mac: "Feche apps pesados no Mac."
        case .network: Self.networkTip(isAirDropOn: settings?.isAirDropOn == true, isUniversalControlOn: settings?.isUniversalControlOn == true)
        case .device: "Desligue o Modo Pouca Energia em Ajustes > Bateria. Se o iPad estiver quente, tire da capa ou do carregador por um tempo."
        }
    }

    func actions(canReduceSpace: Bool, settings: HostSettings?) -> [PerformanceTipAction] {
        switch self {
        case .mac:
            return canReduceSpace ? [.reduceSpace, .showMacApps] : [.showMacApps]
        case .network:
            if settings?.isAirDropOn == true { return [.openMacSettings(.airDrop)] }
            if settings?.isUniversalControlOn == true { return [.openMacSettings(.displays)] }
            return []
        case .device:
            return []
        }
    }

    private static func networkTip(isAirDropOn: Bool, isUniversalControlOn: Bool) -> String {
        switch (isAirDropOn, isUniversalControlOn) {
        case (true, true): "O AirDrop e o Controle Universal do Mac estão ligados e disputam o Wi-Fi."
        case (true, false): "O AirDrop do Mac está ligado e disputa o Wi-Fi."
        case (false, true): "O Controle Universal do Mac está ligado e disputa o Wi-Fi. Ele fica em Monitores > Avançado."
        case (false, false): "Desligue e ligue o Wi-Fi do iPad, ou chegue mais perto do roteador. Se possível, use a rede de 5 GHz."
        }
    }
}
