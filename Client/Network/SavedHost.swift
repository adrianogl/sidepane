import Foundation

struct SavedHost: Codable, Hashable {
    let name: String
    let publicKey: Data
    let fingerprint: String
    let pairingKey: Data
}
