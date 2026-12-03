import Testing
import Network
@testable import SidePane

@Test func subnet24ContainsAddressInSameNetwork() {
    let subnet = WiFiSubnet(address: TestConstants.subnetBase, mask: TestConstants.mask24)
    #expect(subnet.contains(IPv4Address("192.168.1.1")!))
    #expect(subnet.contains(IPv4Address("192.168.1.254")!))
}

@Test func subnet24RejectsOtherThirdOctet() {
    let subnet = WiFiSubnet(address: TestConstants.subnetBase, mask: TestConstants.mask24)
    #expect(!subnet.contains(IPv4Address("192.168.2.20")!))
    #expect(!subnet.contains(IPv4Address("10.0.1.20")!))
}

@Test func subnet16ContainsAnyThirdOctet() {
    let subnet = WiFiSubnet(address: TestConstants.subnetBase, mask: TestConstants.mask16)
    #expect(subnet.contains(IPv4Address("192.168.2.20")!))
    #expect(subnet.contains(IPv4Address("192.168.255.1")!))
}

@Test func subnet16RejectsOtherSecondOctet() {
    let subnet = WiFiSubnet(address: TestConstants.subnetBase, mask: TestConstants.mask16)
    #expect(!subnet.contains(IPv4Address("192.169.1.20")!))
    #expect(!subnet.contains(IPv4Address("172.16.1.20")!))
}
