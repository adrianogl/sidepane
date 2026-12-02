import Foundation

struct HostEncodedFrame: Sendable {
    let data: Data
    let isKeyframe: Bool
    let captureTimestamp: UInt64
    let encodeDuration: UInt64
}
