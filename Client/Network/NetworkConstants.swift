import Foundation
import SidePaneKit

enum NetworkConstants {
    static let knownDeviceNames: Set<String> = ["iPad", "iPhone"]
    static let keychainService = "dev.aglv.sidepane.client"
    static let privateKeyAccount = "privateKey"
    static let deviceIDAccount = "deviceID"
    static let hostsAccount = "hosts"
    static let lastAddressKeyPrefix = "lastAddress."
    static let tailscaleAddressKeyPrefix = "tailscaleAddress."
    static let controlQueueLabel = "dev.aglv.sidepane.control"
    static let controlReceiveChunk = 64 * 1024
    static let probeLogFileName = "probe.log"
    static let modelNameKeyPrefix = "modelName."
    static let artworkDirectoryName = "HostArtwork"
    static let artworkFileExtension = "png"
    static let connectTimeout: DispatchTimeInterval = .seconds(5)
    static let connectTimeoutWithFallback: DispatchTimeInterval = .milliseconds(2500)
    static let pairingTimeout: DispatchTimeInterval = .seconds(Int(SidePaneConstants.pairingWindow.components.seconds))
    static let pingInterval: DispatchTimeInterval = .seconds(Int(SidePaneConstants.pingInterval.components.seconds))
    static let pongTimeoutNanoseconds: UInt64 = 3_000_000_000
    static let tailscalePongTimeoutNanoseconds: UInt64 = 8_000_000_000
    static let weakLinkPongTimeoutNanoseconds: UInt64 = 8_000_000_000
    static let localProbeInterval: Duration = .seconds(10)
    static let localProbeTimeout: DispatchTimeInterval = .seconds(2)
    static let localProbeSuccessesNeeded = 2
    static let localReturnMaxFailures = 3
    static let localReturnStableNanoseconds: UInt64 = 60_000_000_000
    static let localProbeQueueLabel = "dev.aglv.sidepane.local-probe"
    static let videoAliveNanoseconds: UInt64 = 1_000_000_000
    static let reconnectDelay: Duration = .seconds(1)
    static let reconnectGiveUpAfter: Duration = .seconds(60)
    static let failuresBeforeBonjourFallback = 3
    static let tailscaleSuffix = ".ts.net"
    static let tailscaleIPv6Prefix = "fd7a:115c:a1e0:"
    static let wifiInterfaceName = "en0"
    static let tailscaleFirstOctet: UInt8 = 100
    static let tailscaleSecondOctetMask: UInt8 = 0xC0
    static let tailscaleSecondOctetPrefix: UInt8 = 64
}
