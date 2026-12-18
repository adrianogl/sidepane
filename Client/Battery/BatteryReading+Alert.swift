extension BatteryReading {
    var alert: BatteryAlert? {
        guard !isOnPower else { return nil }
        if percent <= BatteryConstants.criticalPercent { return .critical }
        if percent <= BatteryConstants.lowPercent { return .low }
        return nil
    }

    var isAtLastWarning: Bool {
        !isOnPower && percent <= BatteryConstants.lastWarningPercent
    }
}
