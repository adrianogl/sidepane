#if DEBUG
import CryptoKit
import Foundation
import Network
import UIKit

enum MockHostList {
    static func targets(artworkDirectory: String) -> [HostTarget] {
        let artwork = { (name: String) in UIImage(contentsOfFile: (artworkDirectory as NSString).appendingPathComponent(name)) }
        return [
            HostTarget(
                id: "mock:macmini",
                name: "Adriano’s Mac mini",
                endpoint: endpoint("192.168.68.107"),
                origin: .localNetwork,
                savedHost: savedHost(named: "Adriano’s Mac mini"),
                wiredEndpoint: endpoint("192.168.68.117"),
                modelName: "Mac mini",
                artwork: artwork("macmini.png")
            ),
            HostTarget(
                id: "mock:macbookpro",
                name: "MacBook Pro",
                endpoint: endpoint("100.101.4.22"),
                origin: .tailscale,
                savedHost: savedHost(named: "MacBook Pro"),
                modelName: "MacBook Pro",
                artwork: artwork("macbookpro.png")
            ),
            HostTarget(
                id: "mock:imac",
                name: "iMac da sala",
                endpoint: endpoint("192.168.68.120"),
                origin: .localNetwork,
                savedHost: nil,
                modelName: "iMac",
                artwork: artwork("imac.png")
            ),
            HostTarget(
                id: "mock:macstudio",
                name: "Mac Studio",
                endpoint: endpoint("192.168.68.130"),
                origin: .localNetwork,
                savedHost: savedHost(named: "Mac Studio"),
                modelName: "Mac Studio",
                artwork: artwork("macstudio.png"),
                isAvailable: false
            )
        ]
    }

    private static func endpoint(_ host: String) -> NWEndpoint {
        .hostPort(host: NWEndpoint.Host(host), port: 52360)
    }

    private static func savedHost(named name: String) -> SavedHost {
        let key = Curve25519.KeyAgreement.PrivateKey().publicKey.rawRepresentation
        return SavedHost(name: name, publicKey: key, fingerprint: name, pairingKey: Data())
    }
}
#endif
