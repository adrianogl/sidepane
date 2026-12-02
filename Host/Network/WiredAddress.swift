import Darwin
import Foundation
import SystemConfiguration

enum WiredAddress {
    static func currentIPv4() -> String? {
        let wiredNames = Set(
            (SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? [])
                .filter { SCNetworkInterfaceGetInterfaceType($0) == kSCNetworkInterfaceTypeEthernet }
                .compactMap { SCNetworkInterfaceGetBSDName($0) as String? }
        )
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let head else { return nil }
        defer { freeifaddrs(head) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = head
        while let entry = cursor?.pointee {
            defer { cursor = entry.ifa_next }
            let flags = Int32(entry.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_RUNNING != 0,
                  let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_INET),
                  wiredNames.contains(String(cString: entry.ifa_name)) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let text = String(cString: host)
            guard !text.hasPrefix(NetworkConstants.linkLocalIPv4Prefix) else { continue }
            return text
        }
        return nil
    }
}
