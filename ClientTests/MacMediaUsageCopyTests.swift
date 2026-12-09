import SidePaneKit
import Testing
@testable import SidePane

private func usage(
    micApps: [String] = [],
    otherMicApps: [DeviceApp] = [],
    isBlackHoleDefaultInput: Bool = false,
    outputApps: [String] = [],
    otherOutputApps: [DeviceApp] = []
) -> MacMediaUsage {
    MacMediaUsage(
        micApps: micApps,
        otherMicApps: otherMicApps,
        isBlackHoleDefaultInput: isBlackHoleDefaultInput,
        defaultInputName: "",
        outputApps: outputApps,
        otherOutputApps: otherOutputApps
    )
}

@Test func micUsersNameEveryApp() {
    #expect(usage(micApps: ["Zoom"]).micUsersSummary == "Zoom")
    #expect(usage(micApps: ["Zoom", "Chrome"]).micUsersSummary == "Zoom e Chrome")
    #expect(usage(micApps: ["Zoom", "Chrome", "Teams"]).micUsersSummary == "Zoom, Chrome e Teams")
}

@Test func micIdleWhenNoAppRecords() {
    #expect(usage().micUsersSummary == "Nenhum app")
    #expect(usage().micWarnings.isEmpty)
    #expect(!usage().offersMicAsDefault)
}

@Test func otherMicWarnsAndOffersDefaultSwitch() {
    let other = usage(otherMicApps: [DeviceApp(app: "Zoom", device: "Microfone do MacBook Pro")])
    #expect(other.micWarnings == [MediaWarning(title: "O Zoom usa outro microfone", text: "Microfone em uso: Microfone do MacBook Pro.")])
    #expect(other.offersMicAsDefault)
}

@Test func otherMicWithBlackHoleDefaultOnlyAsksToPickIt() {
    let other = usage(otherMicApps: [DeviceApp(app: "Zoom", device: "Microfone do MacBook Pro")], isBlackHoleDefaultInput: true)
    #expect(!other.offersMicAsDefault)
    #expect(other.micWarnings == [MediaWarning(title: "O Zoom usa outro microfone", text: "Microfone em uso: Microfone do MacBook Pro. No Zoom, escolha BlackHole 2ch.")])
}

@Test func otherMicCopyHandlesSeveralAppsAndDevices() {
    let apps = [
        DeviceApp(app: "Zoom", device: "Microfone do MacBook Pro"),
        DeviceApp(app: "Chrome", device: "Microfone do MacBook Pro"),
        DeviceApp(app: "FaceTime", device: "AirPods"),
    ]
    #expect(usage(otherMicApps: apps).micWarnings == [
        MediaWarning(title: "O Zoom e o Chrome usam outro microfone", text: "Microfone em uso: Microfone do MacBook Pro."),
        MediaWarning(title: "O FaceTime usa outro microfone", text: "Microfone em uso: AirPods."),
    ])
    #expect(usage(otherMicApps: Array(apps.prefix(2)), isBlackHoleDefaultInput: true).micWarnings == [
        MediaWarning(title: "O Zoom e o Chrome usam outro microfone", text: "Microfone em uso: Microfone do MacBook Pro. No Zoom e no Chrome, escolha BlackHole 2ch."),
    ])
}

@Test func playingListsEveryAppOnTheMac() {
    #expect(usage().playingSummary == "Nada")
    #expect(usage(outputApps: ["Spotify", "Safari"]).playingSummary == "Spotify e Safari")
    #expect(usage(outputApps: ["Spotify"], otherOutputApps: [DeviceApp(app: "Zoom", device: "Fone USB")]).playingSummary == "Spotify e Zoom")
    #expect(usage(outputApps: ["Spotify"]).outputWarnings.isEmpty)
}

@Test func otherOutputWarnsWithDeviceName() {
    let other = usage(otherOutputApps: [DeviceApp(app: "Zoom", device: "Alto-falantes do MacBook Pro")])
    #expect(other.outputWarnings == [MediaWarning(
        title: "O Zoom também toca no Mac",
        text: "Saída: Alto-falantes do MacBook Pro. O SidePane não deixa essa saída muda. No Zoom, escolha a saída \"Mesmo do sistema\"."
    )])
}

@Test func otherOutputCopyHandlesSeveralApps() {
    let other = usage(otherOutputApps: [
        DeviceApp(app: "Zoom", device: "Fone USB"),
        DeviceApp(app: "Teams", device: "Fone USB"),
    ])
    #expect(other.outputWarnings == [MediaWarning(
        title: "O Zoom e o Teams também tocam no Mac",
        text: "Saída: Fone USB. O SidePane não deixa essa saída muda. No Zoom e no Teams, escolha a saída \"Mesmo do sistema\"."
    )])
}
