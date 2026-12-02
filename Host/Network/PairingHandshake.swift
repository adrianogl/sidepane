import CryptoKit
import Foundation

struct PairingHandshake {
    let deviceID: UUID
    let deviceName: String
    let clientPublic: Curve25519.KeyAgreement.PublicKey
    let commitment: Data
    let hostPairNonce: Data
}
