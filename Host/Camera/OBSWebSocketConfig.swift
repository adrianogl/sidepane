import Foundation

enum OBSWebSocketConfig {
    static func read() -> OBSWebSocketSettings? {
        guard let url = try? fileURL(), let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return settings(from: object)
    }

    static func enable() throws -> OBSWebSocketSettings {
        let url = try fileURL()
        var object: [String: Any] = [:]
        if FileManager.default.fileExists(atPath: url.path) {
            guard let data = try? Data(contentsOf: url),
                  let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw OBSWebSocketError.configUnreadable
            }
            object = existing
        }
        if (object["server_password"] as? String ?? "").isEmpty {
            object["server_password"] = randomPassword()
        }
        if object["server_port"] as? Int == nil {
            object["server_port"] = OBSConstants.webSocketDefaultPort
        }
        object["server_enabled"] = true
        object["auth_required"] = true
        object["first_load"] = false
        if object["alerts_enabled"] == nil {
            object["alerts_enabled"] = false
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted]).write(to: url, options: .atomic)
        return settings(from: object)
    }

    private static func settings(from object: [String: Any]) -> OBSWebSocketSettings {
        OBSWebSocketSettings(
            port: object["server_port"] as? Int ?? OBSConstants.webSocketDefaultPort,
            password: object["server_password"] as? String ?? "",
            isEnabled: object["server_enabled"] as? Bool ?? false
        )
    }

    private static func fileURL() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
            .appendingPathComponent(OBSConstants.webSocketDirectory, isDirectory: true)
            .appendingPathComponent(OBSConstants.webSocketConfigFileName)
    }

    private static func randomPassword() -> String {
        String((0..<OBSConstants.webSocketPasswordLength).compactMap { _ in OBSConstants.webSocketPasswordAlphabet.randomElement() })
    }
}
