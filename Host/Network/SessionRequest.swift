import CryptoKit
import Foundation
import SidePaneKit

struct SessionRequest {
    let deviceName: String
    let pairingKey: SymmetricKey
    let clientNonce: Data
    let videoPort: UInt16
    let display: ClientDisplay
    let video: VideoSize
}
