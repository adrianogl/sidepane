import CryptoKit
import Foundation

enum SessionNonce {
    static func make(counter: UInt64) throws -> AES.GCM.Nonce {
        let prefixCount = SecurityConstants.noncePrefix.count
        return try withUnsafeTemporaryAllocation(byteCount: prefixCount + SecurityConstants.counterByteCount, alignment: 1) { bytes in
            SecurityConstants.noncePrefix.withUnsafeBytes { prefix in
                bytes.copyMemory(from: prefix)
            }
            bytes.writeBigEndian(counter, at: prefixCount)
            return try AES.GCM.Nonce(data: UnsafeRawBufferPointer(bytes))
        }
    }

    static func combined(prefixing sealed: Data) -> Data {
        let prefix = SecurityConstants.noncePrefix
        var combined = Data(count: prefix.count + sealed.count)
        combined.withUnsafeMutableBytes { destination in
            prefix.withUnsafeBytes { destination.copyMemory(from: $0) }
            sealed.withUnsafeBytes { source in
                UnsafeMutableRawBufferPointer(rebasing: destination[prefix.count...]).copyMemory(from: source)
            }
        }
        return combined
    }
}
