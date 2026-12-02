import CryptoKit
import Foundation

public enum HostFingerprint {
    public static func make(publicKey: Data) -> String {
        SHA256.hash(data: publicKey)
            .prefix(SidePaneConstants.fingerprintByteCount)
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
