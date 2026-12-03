import CryptoKit

struct SessionHandshake {
    let deviceName: String
    let videoPort: UInt16
    let videoKey: SymmetricKey
    let cameraKey: SymmetricKey
    let audioKey: SymmetricKey
}
