import CryptoKit
import Foundation

public struct SessionOpener: Sendable {
    private let key: SymmetricKey
    private let requiresIncreasingCounter: Bool
    private var window = ReplayWindow()

    public init(key: SymmetricKey, requiresIncreasingCounter: Bool = false) {
        self.key = key
        self.requiresIncreasingCounter = requiresIncreasingCounter
    }

    public mutating func open(_ sealed: Data) throws -> Data {
        guard sealed.count >= SessionCipher.overhead else { throw SecurityError.sealedDataTooShort }
        let counter: UInt64 = sealed.withUnsafeBytes { $0.readBigEndian(at: 0) }
        guard isAcceptable(counter) else { throw SecurityError.replayedCounter }
        let plaintext: Data
        do {
            let box = try AES.GCM.SealedBox(combined: SessionNonce.combined(prefixing: sealed))
            plaintext = try AES.GCM.open(box, using: key)
        } catch {
            throw SecurityError.authenticationFailed
        }
        window.mark(counter)
        return plaintext
    }

    private func isAcceptable(_ counter: UInt64) -> Bool {
        guard requiresIncreasingCounter else { return window.accepts(counter) }
        return counter == window.nextExpected
    }
}
