import CryptoKit
import Foundation

public struct SessionCipher: Sendable {
    public static let overhead = SecurityConstants.counterByteCount + SecurityConstants.tagByteCount

    private let key: SymmetricKey
    public private(set) var nextCounter: UInt64 = 0

    public init(key: SymmetricKey) {
        self.key = key
    }

    public mutating func seal<Plaintext: DataProtocol>(_ plaintext: Plaintext) throws -> Data {
        guard nextCounter < .max else { throw SecurityError.counterExhausted }
        let box = try AES.GCM.seal(plaintext, using: key, nonce: SessionNonce.make(counter: nextCounter))
        guard var sealed = box.combined else { throw SecurityError.invalidNonceLength }
        nextCounter += 1
        sealed.removeFirst(SecurityConstants.noncePrefix.count)
        return sealed
    }
}
