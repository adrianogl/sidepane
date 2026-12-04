import Foundation
import Network
import Testing
@testable import SidePane

private func makeTarget(
    origin: HostOrigin = .localNetwork,
    paired: Bool = true,
    wired: Bool = false,
    tailscale: Bool = false,
    available: Bool = true
) -> HostTarget {
    HostTarget(
        id: "mac",
        name: "Mac",
        endpoint: TestConstants.lanEndpoint,
        origin: origin,
        savedHost: paired ? SavedHost(name: "Mac", publicKey: Data(), fingerprint: "fp", pairingKey: Data()) : nil,
        wiredEndpoint: wired ? TestConstants.lanEndpoint : nil,
        tailscaleEndpoint: tailscale ? TestConstants.lanEndpoint : nil,
        isAvailable: available
    )
}

@Test func linksForLocalWifiOnly() {
    #expect(makeTarget().links == [.wifi])
}

@Test func linksForLocalWithWired() {
    #expect(makeTarget(wired: true).links == [.wired, .wifi])
}

@Test func linksForLocalWithTailscale() {
    #expect(makeTarget(tailscale: true).links == [.wifi, .tailscale])
}

@Test func linksForLocalWithWiredAndTailscale() {
    #expect(makeTarget(wired: true, tailscale: true).links == [.wired, .wifi, .tailscale])
}

@Test func linksForTailscaleOriginIgnoreOtherEndpoints() {
    #expect(makeTarget(origin: .tailscale, wired: true, tailscale: true).links == [.tailscale])
}

@Test func hintForWifiOnly() {
    #expect(makeTarget().hint == "Conecta pelo Wi-Fi.")
}

@Test func hintForWifiWithTailscale() {
    #expect(makeTarget(tailscale: true).hint == "Conecta pelo Wi-Fi. Se não der, usa o Tailscale.")
}

@Test func hintForWiredWithWifiFallback() {
    #expect(makeTarget(wired: true).hint == "Conecta pelo cabo de rede do Mac. Se não der, usa o Wi-Fi.")
}

@Test func hintForWiredWifiAndTailscale() {
    #expect(makeTarget(wired: true, tailscale: true).hint == "Conecta pelo cabo de rede do Mac. Se não der, usa o Wi-Fi e depois o Tailscale.")
}

@Test func hintForTailscaleOrigin() {
    #expect(makeTarget(origin: .tailscale).hint == "Fora desta rede. Pela internet a imagem demora mais para chegar.")
}

@Test func hintForUnavailableTakesPrecedenceOverUnpaired() {
    let hint = makeTarget(paired: false, available: false).hint
    #expect(hint == "Não apareceu nesta rede. Veja se o Mac está ligado e com o SidePane aberto.")
}

@Test func hintForUnpairedAvailable() {
    #expect(makeTarget(paired: false).hint == "No Mac, abra Parear iPad ou iPhone no menu do SidePane e toque em Parear aqui.")
}

@Test func isPairedFollowsSavedHost() {
    #expect(makeTarget(paired: true).isPaired)
    #expect(!makeTarget(paired: false).isPaired)
}
