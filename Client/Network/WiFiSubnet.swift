import Darwin
import Network

struct WiFiSubnet: Equatable {
    let address: UInt32
    let mask: UInt32

    static func current() -> WiFiSubnet? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            guard String(cString: entry.ifa_name) == NetworkConstants.wifiInterfaceName,
                  let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_INET),
                  let netmask = entry.ifa_netmask else { continue }
            return WiFiSubnet(address: ipv4(address), mask: ipv4(netmask))
        }
        return nil
    }

    func contains(_ address: IPv4Address) -> Bool {
        let value = address.rawValue.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        return value & mask == self.address & mask
    }

    private static func ipv4(_ pointer: UnsafeMutablePointer<sockaddr>) -> UInt32 {
        pointer.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
    }
}
