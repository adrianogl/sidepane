extension BatteryReading {
    var pillTitle: String {
        let title = "Bateria \(percent)%"
        return alert == .critical ? title + BatteryConstants.chargerHint : title
    }

    var panelValue: String {
        isOnPower ? "\(percent)%" + BatteryConstants.chargingSuffix : "\(percent)%"
    }

    @MainActor
    var lastWarningNotice: String {
        "O \(ClientDevice.current.name) está com \(percent)% de bateria. Quando ele desligar, a sessão com o Mac cai."
    }
}
