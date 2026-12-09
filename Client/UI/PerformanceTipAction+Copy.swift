extension PerformanceTipAction {
    var title: String {
        switch self {
        case .reduceSpace: "Desligar Mais espaço"
        case .showMacApps: "Ver apps no Mac"
        case .openMacSettings: "Abrir ajustes no Mac"
        }
    }

    var doneTitle: String? {
        switch self {
        case .openMacSettings: "Ajustes aberto na tela do Mac"
        case .reduceSpace, .showMacApps: nil
        }
    }
}
