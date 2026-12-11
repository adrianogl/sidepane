import Foundation
import LocalAuthentication
import Security

enum MacPasswordStore {
    static func contains(fingerprint: String) -> Bool {
        var query = baseQuery(fingerprint: fingerprint)
        query[kSecReturnAttributes] = true
        let context = LAContext()
        context.interactionNotAllowed = true
        query[kSecUseAuthenticationContext] = context
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    static func save(_ password: String, fingerprint: String) -> MacPasswordFailure? {
        guard let access = SecAccessControlCreateWithFlags(
            nil,
            kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
            .biometryCurrentSet,
            nil
        ) else { return .biometryUnavailable }
        SecItemDelete(baseQuery(fingerprint: fingerprint) as CFDictionary)
        var item = baseQuery(fingerprint: fingerprint)
        item[kSecValueData] = Data(password.utf8)
        item[kSecAttrAccessControl] = access
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            NSLog("SidePane: mac password save failed (%d)", status)
            return .biometryUnavailable
        }
        return nil
    }

    static func read(fingerprint: String, reason: String) -> Result<String, MacPasswordFailure> {
        var query = baseQuery(fingerprint: fingerprint)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        let context = LAContext()
        context.localizedReason = reason
        query[kSecUseAuthenticationContext] = context
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data, let password = String(data: data, encoding: .utf8) else { return .failure(.missing) }
            return .success(password)
        case errSecUserCanceled:
            return .failure(.canceled)
        case errSecItemNotFound:
            return .failure(.missing)
        default:
            NSLog("SidePane: mac password read failed (%d)", status)
            return .failure(.authenticationFailed)
        }
    }

    static func delete(fingerprint: String) {
        SecItemDelete(baseQuery(fingerprint: fingerprint) as CFDictionary)
    }

    private static func baseQuery(fingerprint: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: MacPasswordConstants.keychainService,
            kSecAttrAccount: fingerprint
        ]
    }
}
