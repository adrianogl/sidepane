import CryptoKit
import Foundation

public enum PairingSecret {
    public static func derive(
        localPrivate: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Curve25519.KeyAgreement.PublicKey,
        hostPublic: Curve25519.KeyAgreement.PublicKey,
        clientPublic: Curve25519.KeyAgreement.PublicKey
    ) throws -> SymmetricKey {
        let sharedSecret: SharedSecret
        do {
            sharedSecret = try localPrivate.sharedSecretFromKeyAgreement(with: peerPublic)
        } catch {
            throw SecurityError.weakSharedSecret
        }
        let isAllZero = sharedSecret.withUnsafeBytes { bytes in bytes.allSatisfy { $0 == 0 } }
        guard !isAllZero else { throw SecurityError.weakSharedSecret }
        return sharedSecret.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: SecurityConstants.pairingSalt,
            sharedInfo: hostPublic.rawRepresentation + clientPublic.rawRepresentation,
            outputByteCount: SecurityConstants.keyByteCount
        )
    }
}
