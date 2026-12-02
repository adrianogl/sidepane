import CryptoKit
import Foundation

struct PairedDevice: Codable, Sendable {
    let name: String
    let pairingKey: Data

    var symmetricKey: SymmetricKey { SymmetricKey(data: pairingKey) }
}
