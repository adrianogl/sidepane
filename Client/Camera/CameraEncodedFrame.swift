import Foundation

struct CameraEncodedFrame: Sendable {
    let data: Data
    let isKeyframe: Bool
    let captureTimestamp: UInt64
}
