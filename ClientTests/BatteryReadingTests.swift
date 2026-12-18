import Testing
@testable import SidePane

@Test(arguments: [
    (64, false, nil),
    (21, false, nil),
    (20, false, BatteryAlert.low),
    (11, false, BatteryAlert.low),
    (10, false, BatteryAlert.critical),
    (1, false, BatteryAlert.critical),
    (7, true, nil),
    (100, true, nil),
] as [(Int, Bool, BatteryAlert?)])
func alertFollowsLevelOnlyOnBattery(percent: Int, isOnPower: Bool, expected: BatteryAlert?) {
    #expect(BatteryReading(percent: percent, isOnPower: isOnPower).alert == expected)
}

@Test func criticalPillAsksForCharger() {
    #expect(BatteryReading(percent: 18, isOnPower: false).pillTitle == "Bateria 18%")
    #expect(BatteryReading(percent: 7, isOnPower: false).pillTitle == "Bateria 7% · ligue o carregador")
}

@Test func lastWarningFiresOncePerDischarge() {
    var tracker = BatteryWarningTracker()
    let readings = [
        BatteryReading(percent: 6, isOnPower: false),
        BatteryReading(percent: 5, isOnPower: false),
        BatteryReading(percent: 4, isOnPower: false),
        BatteryReading(percent: 4, isOnPower: true),
        BatteryReading(percent: 4, isOnPower: false),
    ]
    let warnings = readings.map { tracker.shouldWarn(for: $0) }
    #expect(warnings == [false, true, false, false, true])
}
