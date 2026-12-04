import CryptoKit
import Foundation

public struct SessionKeys: Sendable {
    public let hostToClient: SymmetricKey
    public let clientToHost: SymmetricKey
    public let videoHostToClient: SymmetricKey
    public let videoClientToHost: SymmetricKey
    public let audioHostToClient: SymmetricKey
    public let audioClientToHost: SymmetricKey

    public static func makeNonce() -> Data {
        var generator = SystemRandomNumberGenerator()
        return Data((0..<SecurityConstants.sessionNonceByteCount).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
    }

    public static func derive(pairingKey: SymmetricKey, hostNonce: Data, clientNonce: Data) throws -> SessionKeys {
        guard hostNonce.count == SecurityConstants.sessionNonceByteCount,
              clientNonce.count == SecurityConstants.sessionNonceByteCount
        else { throw SecurityError.invalidNonceLength }
        func key(_ label: Data) -> SymmetricKey {
            HKDF<SHA256>.deriveKey(
                inputKeyMaterial: pairingKey,
                info: SecurityConstants.sessionLabel + label + hostNonce + clientNonce,
                outputByteCount: SecurityConstants.keyByteCount
            )
        }
        return SessionKeys(
            hostToClient: key(SecurityConstants.hostToClientControlLabel),
            clientToHost: key(SecurityConstants.clientToHostControlLabel),
            videoHostToClient: key(SecurityConstants.hostToClientVideoLabel),
            videoClientToHost: key(SecurityConstants.clientToHostVideoLabel),
            audioHostToClient: key(SecurityConstants.hostToClientAudioLabel),
            audioClientToHost: key(SecurityConstants.clientToHostAudioLabel)
        )
    }
}
