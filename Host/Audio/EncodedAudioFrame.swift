import Foundation

struct EncodedAudioFrame: Sendable {
    let captureTimestamp: UInt64
    let data: Data
}
