import Foundation
import Network

enum CameraConstants {
    static let receiverQueueLabel = "dev.aglv.sidepane.camera"
    static let expiryInterval: DispatchTimeInterval = .milliseconds(5)
    static let expiryLeeway: DispatchTimeInterval = .milliseconds(1)
    static let lossKeyframeRequestInterval: UInt64 = 250_000_000
    static let waitingKeyframeRequestInterval: UInt64 = 1_000_000_000
    static let periodicKeyframeRequestInterval: UInt64 = 2_000_000_000
    static let localStreamHost = "127.0.0.1"
    static let localStreamPort: NWEndpoint.Port = 52370
    static let localStreamRecoveryInterval: UInt64 = 1_000_000_000
    static let localStreamURL = "udp://\(localStreamHost):\(localStreamPort.rawValue)"
}
