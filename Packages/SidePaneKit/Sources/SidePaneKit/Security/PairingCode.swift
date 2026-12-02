import CryptoKit
import Foundation

public enum PairingCode {
    public static func make(
        hostPublic: Curve25519.KeyAgreement.PublicKey,
        clientPublic: Curve25519.KeyAgreement.PublicKey,
        hostPairNonce: Data,
        clientPairNonce: Data,
        pairingKey: SymmetricKey
    ) throws -> String {
        guard hostPairNonce.count == SecurityConstants.pairingNonceByteCount,
              clientPairNonce.count == SecurityConstants.pairingNonceByteCount
        else { throw SecurityError.invalidNonceLength }
        let message = SecurityConstants.pairingCodeLabel
            + hostPublic.rawRepresentation
            + clientPublic.rawRepresentation
            + hostPairNonce
            + clientPairNonce
        let mac = Data(HMAC<SHA256>.authenticationCode(for: message, using: pairingKey))
        let leading = mac.prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        let value = leading % SecurityConstants.pairingCodeModulus
        let digits = String(value)
        return String(repeating: "0", count: SecurityConstants.pairingCodeDigits - digits.count) + digits
    }
}
