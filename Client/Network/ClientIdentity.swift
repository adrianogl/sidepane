import CryptoKit
import Foundation

struct ClientIdentity {
    let deviceID: UUID
    let deviceName: String
    let privateKey: Curve25519.KeyAgreement.PrivateKey
}
