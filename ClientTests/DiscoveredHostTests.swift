import Network
import SidePaneKit
import Testing
@testable import SidePane

private func makeHost(wired: String?) -> DiscoveredHost {
    DiscoveredHost(
        name: "Mac",
        fingerprint: "fp",
        endpoint: .service(name: "Mac", type: "_sidepane._tcp", domain: "local", interface: nil),
        wiredAddress: wired.flatMap { IPv4Address($0) },
        modelName: nil
    )
}

@Test func wiredEndpointReturnedWhenAddressIsInSubnet() {
    let endpoint = makeHost(wired: "192.168.1.9").wiredEndpoint(reachableFrom: TestConstants.homeSubnet)
    #expect(endpoint == .hostPort(host: .ipv4(IPv4Address("192.168.1.9")!), port: NWEndpoint.Port(rawValue: SidePaneConstants.controlPort)!))
}

@Test func wiredEndpointNilWhenAddressIsOutsideSubnet() {
    #expect(makeHost(wired: "10.0.0.9").wiredEndpoint(reachableFrom: TestConstants.homeSubnet) == nil)
}

@Test func wiredEndpointNilWithoutSubnet() {
    #expect(makeHost(wired: "192.168.1.9").wiredEndpoint(reachableFrom: nil) == nil)
}

@Test func wiredEndpointNilWithoutWiredAddress() {
    #expect(makeHost(wired: nil).wiredEndpoint(reachableFrom: TestConstants.homeSubnet) == nil)
}
