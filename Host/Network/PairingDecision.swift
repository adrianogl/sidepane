import CryptoKit
import Foundation

struct PairingDecision {
    let deviceID: UUID
    let deviceName: String
    let pairingKey: SymmetricKey
    var hostAccepted = false
    var clientAccepted = false

    var isComplete: Bool { hostAccepted && clientAccepted }
}
