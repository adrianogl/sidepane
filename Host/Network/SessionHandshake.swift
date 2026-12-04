import CryptoKit
import SidePaneKit

struct SessionHandshake {
    let deviceName: String
    let display: ClientDisplay
    let videoPort: UInt16
    let videoKey: SymmetricKey
    let cameraKey: SymmetricKey
    let audioKey: SymmetricKey
    let micKey: SymmetricKey
}
