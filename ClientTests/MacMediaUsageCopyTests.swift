import SidePaneKit
import Testing
@testable import SidePane

private func usage(micApps: [String] = [], otherMicApps: [OtherMicApp] = [], isBlackHoleDefaultInput: Bool = false) -> MacMediaUsage {
    MacMediaUsage(micApps: micApps, otherMicApps: otherMicApps, isBlackHoleDefaultInput: isBlackHoleDefaultInput, defaultInputName: "")
}

@Test func micInUseNamesEveryApp() {
    #expect(usage(micApps: ["Zoom"]).micLines(deviceName: "iPad") == [MediaUsageLine(tone: .active, text: "Em uso pelo Zoom")])
    #expect(usage(micApps: ["Zoom", "Chrome"]).micLines(deviceName: "iPad") == [MediaUsageLine(tone: .active, text: "Em uso pelo Zoom e pelo Chrome")])
    #expect(usage(micApps: ["Zoom", "Chrome", "Teams"]).micLines(deviceName: "iPad") == [MediaUsageLine(tone: .active, text: "Em uso pelo Zoom, pelo Chrome e pelo Teams")])
}

@Test func micIdleWhenNoAppRecords() {
    #expect(usage().micLines(deviceName: "iPad") == [MediaUsageLine(tone: .idle, text: "Nenhum app do Mac está usando")])
    #expect(usage().micSwitchNote == nil)
    #expect(!usage().offersMicAsDefault)
}

@Test func otherMicWarnsAndOffersDefaultSwitch() {
    let other = usage(otherMicApps: [OtherMicApp(app: "Zoom", device: "Microfone do MacBook Pro")])
    #expect(other.micLines(deviceName: "iPad") == [MediaUsageLine(tone: .warning, text: "O Zoom está usando o Microfone do MacBook Pro, não o do iPad.")])
    #expect(other.offersMicAsDefault)
    #expect(other.micSwitchNote == "Isso muda o microfone padrão do Mac. Se o Zoom tiver outro escolhido, troque nele para BlackHole 2ch.")
}

@Test func otherMicWithBlackHoleDefaultOnlyAsksToPickIt() {
    let other = usage(otherMicApps: [OtherMicApp(app: "Zoom", device: "Microfone do MacBook Pro")], isBlackHoleDefaultInput: true)
    #expect(!other.offersMicAsDefault)
    #expect(other.micSwitchNote == "No Zoom, escolha BlackHole 2ch.")
}

@Test func otherMicCopyHandlesSeveralApps() {
    let other = usage(otherMicApps: [
        OtherMicApp(app: "Zoom", device: "Microfone do MacBook Pro"),
        OtherMicApp(app: "Chrome", device: "Microfone do MacBook Pro"),
    ])
    #expect(other.micLines(deviceName: "iPhone") == [MediaUsageLine(tone: .warning, text: "O Zoom e o Chrome estão usando o Microfone do MacBook Pro, não o do iPhone.")])
    #expect(other.micSwitchNote == "Isso muda o microfone padrão do Mac. Se o Zoom e o Chrome tiverem outro escolhido, troque neles para BlackHole 2ch.")
    let blackHoleDefault = usage(otherMicApps: other.otherMicApps, isBlackHoleDefaultInput: true)
    #expect(blackHoleDefault.micSwitchNote == "No Zoom e no Chrome, escolha BlackHole 2ch.")
}
