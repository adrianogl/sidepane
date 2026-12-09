import Foundation

struct PairedDeviceStore: Sendable {
    let keychain: KeychainStore

    func device(for deviceID: UUID) -> PairedDevice? {
        guard let data = keychain.data(for: Self.account(for: deviceID)) else { return nil }
        return try? JSONDecoder().decode(PairedDevice.self, from: data)
    }

    func save(_ device: PairedDevice, for deviceID: UUID) -> Bool {
        guard let data = try? JSONEncoder().encode(device) else { return false }
        return keychain.set(data, for: Self.account(for: deviceID))
    }

    func removeAll() {
        for account in keychain.accounts() where account.hasPrefix(PairingStoreConstants.deviceAccountPrefix) {
            keychain.removeData(for: account)
        }
    }

    func all() -> [UUID: PairedDevice] {
        var devices: [UUID: PairedDevice] = [:]
        for account in keychain.accounts() where account.hasPrefix(PairingStoreConstants.deviceAccountPrefix) {
            guard let deviceID = UUID(uuidString: String(account.dropFirst(PairingStoreConstants.deviceAccountPrefix.count))),
                  let device = device(for: deviceID) else { continue }
            devices[deviceID] = device
        }
        return devices
    }

    func removeAll(except keptID: UUID) {
        for account in keychain.accounts() where account.hasPrefix(PairingStoreConstants.deviceAccountPrefix) && account != Self.account(for: keptID) {
            keychain.removeData(for: account)
        }
    }

    private static func account(for deviceID: UUID) -> String {
        PairingStoreConstants.deviceAccountPrefix + deviceID.uuidString
    }
}
