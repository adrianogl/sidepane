import CryptoKit
import Foundation

public enum Pairing {
    public static func makePrivateKey() -> Curve25519.KeyAgreement.PrivateKey {
        Curve25519.KeyAgreement.PrivateKey()
    }

    public static func makeNonce() -> Data {
        var generator = SystemRandomNumberGenerator()
        return Data((0..<SecurityConstants.pairingNonceByteCount).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
    }

    public static func publicKey(from rawRepresentation: Data) throws -> Curve25519.KeyAgreement.PublicKey {
        guard rawRepresentation.count == SecurityConstants.keyByteCount else { throw SecurityError.invalidPublicKey }
        do {
            return try Curve25519.KeyAgreement.PublicKey(rawRepresentation: rawRepresentation)
        } catch {
            throw SecurityError.invalidPublicKey
        }
    }
}
