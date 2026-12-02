import CryptoKit
import Foundation
import SidePaneKit

struct HostIdentity: Sendable {
    let privateKey: Curve25519.KeyAgreement.PrivateKey
    let publicKeyData: Data
    let fingerprint: String

    var publicKey: Curve25519.KeyAgreement.PublicKey { privateKey.publicKey }

    init(privateKey: Curve25519.KeyAgreement.PrivateKey) {
        self.privateKey = privateKey
        publicKeyData = privateKey.publicKey.rawRepresentation
        fingerprint = HostFingerprint.make(publicKey: publicKeyData)
    }

    static func loadOrCreate(from store: KeychainStore) throws -> HostIdentity {
        if let stored = store.data(for: PairingStoreConstants.hostKeyAccount),
           let privateKey = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: stored) {
            return HostIdentity(privateKey: privateKey)
        }
        let privateKey = Pairing.makePrivateKey()
        guard store.set(privateKey.rawRepresentation, for: PairingStoreConstants.hostKeyAccount) else {
            throw HostIdentityError.keychainWriteFailed
        }
        return HostIdentity(privateKey: privateKey)
    }
}
