import CryptoKit
import Foundation
import Security
import UIKit

final class HostStore {
    let privateKey: Curve25519.KeyAgreement.PrivateKey
    let deviceID: UUID
    private(set) var hosts: [SavedHost]
    private let defaults: UserDefaults
    private var artworkCache: [String: UIImage] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        privateKey = Self.loadPrivateKey()
        deviceID = Self.loadDeviceID()
        hosts = Self.read(NetworkConstants.hostsAccount).flatMap { try? JSONDecoder().decode([SavedHost].self, from: $0) } ?? []
        for host in hosts {
            guard let address = lastAddress(for: host.fingerprint), address.isTailscale else { continue }
            setLastAddress(address, for: host.fingerprint)
            defaults.removeObject(forKey: NetworkConstants.lastAddressKeyPrefix + host.fingerprint)
        }
    }

    func save(_ host: SavedHost, address: HostAddress?) {
        hosts.removeAll { $0.fingerprint == host.fingerprint }
        hosts.append(host)
        persistHosts()
        guard let address else { return }
        setLastAddress(address, for: host.fingerprint)
    }

    func remove(fingerprint: String) {
        hosts.removeAll { $0.fingerprint == fingerprint }
        persistHosts()
        defaults.removeObject(forKey: NetworkConstants.lastAddressKeyPrefix + fingerprint)
        defaults.removeObject(forKey: NetworkConstants.tailscaleAddressKeyPrefix + fingerprint)
        defaults.removeObject(forKey: NetworkConstants.modelNameKeyPrefix + fingerprint)
        artworkCache[fingerprint] = nil
        if let url = artworkURL(for: fingerprint) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    func modelName(for fingerprint: String) -> String? {
        defaults.string(forKey: NetworkConstants.modelNameKeyPrefix + fingerprint)
    }

    func artwork(for fingerprint: String) -> UIImage? {
        if let cached = artworkCache[fingerprint] { return cached }
        guard let url = artworkURL(for: fingerprint), let image = UIImage(contentsOfFile: url.path) else { return nil }
        artworkCache[fingerprint] = image
        return image
    }

    func saveDetails(modelName: String, artwork: Data, for fingerprint: String) {
        if !modelName.isEmpty {
            defaults.set(modelName, forKey: NetworkConstants.modelNameKeyPrefix + fingerprint)
        }
        guard let image = UIImage(data: artwork), let url = artworkURL(for: fingerprint) else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try artwork.write(to: url, options: .atomic)
            artworkCache[fingerprint] = image
        } catch {
            NSLog("SidePane: saving artwork failed: %@", String(describing: error))
        }
    }

    private func artworkURL(for fingerprint: String) -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent(NetworkConstants.artworkDirectoryName, isDirectory: true)
            .appendingPathComponent(fingerprint)
            .appendingPathExtension(NetworkConstants.artworkFileExtension)
    }

    func host(withFingerprint fingerprint: String?) -> SavedHost? {
        guard let fingerprint else { return nil }
        return hosts.first { $0.fingerprint == fingerprint }
    }

    func host(at address: HostAddress) -> SavedHost? {
        hosts.first { lastAddress(for: $0.fingerprint) == address || tailscaleAddress(for: $0.fingerprint) == address }
    }

    func lastAddress(for fingerprint: String) -> HostAddress? {
        address(forKey: NetworkConstants.lastAddressKeyPrefix + fingerprint)
    }

    func tailscaleAddress(for fingerprint: String) -> HostAddress? {
        address(forKey: NetworkConstants.tailscaleAddressKeyPrefix + fingerprint)
    }

    func setLastAddress(_ address: HostAddress, for fingerprint: String) {
        guard let data = try? JSONEncoder().encode(address) else { return }
        let prefix = address.isTailscale ? NetworkConstants.tailscaleAddressKeyPrefix : NetworkConstants.lastAddressKeyPrefix
        defaults.set(data, forKey: prefix + fingerprint)
    }

    private func address(forKey key: String) -> HostAddress? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(HostAddress.self, from: data)
    }

    private func persistHosts() {
        guard let data = try? JSONEncoder().encode(hosts) else { return }
        Self.write(data, account: NetworkConstants.hostsAccount)
    }

    private static func loadPrivateKey() -> Curve25519.KeyAgreement.PrivateKey {
        if let data = read(NetworkConstants.privateKeyAccount),
           let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: data) {
            return key
        }
        let key = Curve25519.KeyAgreement.PrivateKey()
        write(key.rawRepresentation, account: NetworkConstants.privateKeyAccount)
        return key
    }

    private static func loadDeviceID() -> UUID {
        if let data = read(NetworkConstants.deviceIDAccount),
           let text = String(data: data, encoding: .utf8),
           let id = UUID(uuidString: text) {
            return id
        }
        let id = UUID()
        write(Data(id.uuidString.utf8), account: NetworkConstants.deviceIDAccount)
        return id
    }

    private static func baseQuery(account: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: NetworkConstants.keychainService,
            kSecAttrAccount: account
        ]
    }

    private static func read(_ account: String) -> Data? {
        var query = baseQuery(account: account)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func write(_ data: Data, account: String) {
        let query = baseQuery(account: account)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData: data] as CFDictionary)
        guard status == errSecItemNotFound else {
            if status != errSecSuccess { NSLog("SidePane: keychain update %@ failed (%d)", account, status) }
            return
        }
        var item = query
        item[kSecValueData] = data
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        if addStatus != errSecSuccess { NSLog("SidePane: keychain add %@ failed (%d)", account, addStatus) }
    }
}
