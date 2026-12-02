import CryptoKit
import Foundation

public enum PairingCommitment {
    public static func make(clientPublic: Curve25519.KeyAgreement.PublicKey, clientPairNonce: Data) -> Data {
        let message = SecurityConstants.pairingCommitmentLabel + clientPublic.rawRepresentation + clientPairNonce
        return Data(SHA256.hash(data: message))
    }

    public static func matches(_ commitment: Data, clientPublic: Curve25519.KeyAgreement.PublicKey, clientPairNonce: Data) -> Bool {
        guard clientPairNonce.count == SecurityConstants.pairingNonceByteCount else { return false }
        let expected = make(clientPublic: clientPublic, clientPairNonce: clientPairNonce)
        guard commitment.count == expected.count else { return false }
        return zip(commitment, expected).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }

    public static func verify(_ commitment: Data, clientPublic: Curve25519.KeyAgreement.PublicKey, clientPairNonce: Data) throws {
        guard matches(commitment, clientPublic: clientPublic, clientPairNonce: clientPairNonce) else {
            throw SecurityError.commitmentMismatch
        }
    }
}
