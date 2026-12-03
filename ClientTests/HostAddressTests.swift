import Testing
import SidePaneKit
@testable import SidePane

@Test func parsingUsesDefaultPortWhenMissing() {
    let address = HostAddress(parsing: "192.168.1.5")
    #expect(address?.host == "192.168.1.5")
    #expect(address?.port == SidePaneConstants.controlPort)
}

@Test func parsingReadsExplicitPort() {
    let address = HostAddress(parsing: "192.168.1.5:7000")
    #expect(address?.host == "192.168.1.5")
    #expect(address?.port == 7000)
}

@Test func parsingTrimsSurroundingWhitespace() {
    let address = HostAddress(parsing: "  mac.local:7000 \n")
    #expect(address?.host == "mac.local")
    #expect(address?.port == 7000)
}

@Test func parsingRejectsEmptyAndBlankText() {
    #expect(HostAddress(parsing: "") == nil)
    #expect(HostAddress(parsing: "   ") == nil)
}

@Test func parsingUsesCustomDefaultPort() {
    #expect(HostAddress(parsing: "mac.local", defaultPort: 9000)?.port == 9000)
}

@Test func tailscaleIPv4RangeBoundaries() {
    #expect(HostAddress(host: "100.64.0.1").isTailscale)
    #expect(HostAddress(host: "100.100.50.2").isTailscale)
    #expect(HostAddress(host: "100.127.255.254").isTailscale)
    #expect(!HostAddress(host: "100.63.255.255").isTailscale)
    #expect(!HostAddress(host: "100.128.0.1").isTailscale)
}

@Test func tailscaleMagicDNSNameIsTailscale() {
    #expect(HostAddress(host: "mac.tail1234.ts.net").isTailscale)
    #expect(HostAddress(host: "Mac.Tail1234.TS.NET").isTailscale)
}

@Test func tailscaleIPv6PrefixIsTailscale() {
    #expect(HostAddress(host: "fd7a:115c:a1e0:ab12::1").isTailscale)
}

@Test func lanAddressesAreNotTailscale() {
    #expect(!HostAddress(host: "192.168.1.5").isTailscale)
    #expect(!HostAddress(host: "10.0.0.5").isTailscale)
    #expect(!HostAddress(host: "mac.local").isTailscale)
}
