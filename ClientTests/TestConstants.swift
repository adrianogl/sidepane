import Network
@testable import SidePane

enum TestConstants {
    static let mask24: UInt32 = 0xFFFF_FF00
    static let mask16: UInt32 = 0xFFFF_0000
    static let subnetBase: UInt32 = 192 << 24 | 168 << 16 | 1 << 8 | 20
    static let homeSubnet = WiFiSubnet(address: subnetBase, mask: mask24)
    static let fingerprint = "fp-1"
    static let lanAddress = HostAddress(host: "192.168.1.5", port: 7000)
    static let tailscaleAddress = HostAddress(host: "100.100.1.2", port: 7000)
    static let lanEndpoint = NWEndpoint.hostPort(host: "192.168.1.5", port: 7000)
}
