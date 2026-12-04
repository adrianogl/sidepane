import Foundation

enum SymbolicHotKeys {
    static func areSpaceShortcutsEnabled() -> Bool {
        let hotKeys = UserDefaults(suiteName: InputConstants.symbolicHotKeysSuite)?
            .dictionary(forKey: InputConstants.symbolicHotKeysKey) ?? [:]
        return InputConstants.spaceShortcutHotKeyIDs.allSatisfy { id in
            guard let entry = hotKeys[String(id)] as? [String: Any],
                  let enabled = entry[InputConstants.symbolicHotKeyEnabledKey] as? Bool
            else { return true }
            return enabled
        }
    }
}
