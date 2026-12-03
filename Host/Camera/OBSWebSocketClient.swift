import CryptoKit
import Foundation

final class OBSWebSocketClient: @unchecked Sendable {
    private let task: URLSessionWebSocketTask
    private var nextRequestID = 0

    init(port: Int) throws {
        var components = URLComponents()
        components.scheme = "ws"
        components.host = OBSConstants.webSocketHost
        components.port = port
        guard let url = components.url else { throw OBSWebSocketError.invalidAddress }
        task = URLSession.shared.webSocketTask(with: url)
        task.resume()
    }

    func close() {
        task.cancel(with: .normalClosure, reason: nil)
    }

    func request(_ type: String, data: [String: Any] = [:]) async throws -> OBSRequestResult {
        nextRequestID += 1
        let id = String(nextRequestID)
        try await send(op: OBSConstants.opRequest, data: ["requestType": type, "requestId": id, "requestData": data])
        while true {
            let message = try await receive()
            guard message.op == OBSConstants.opRequestResponse, message.data["requestId"] as? String == id else { continue }
            let status = message.data["requestStatus"] as? [String: Any]
            return OBSRequestResult(
                succeeded: status?["result"] as? Bool ?? false,
                code: status?["code"] as? Int ?? 0,
                data: message.data["responseData"] as? [String: Any] ?? [:]
            )
        }
    }

    func identify(password: String) async throws {
        let hello = try await receive()
        guard hello.op == OBSConstants.opHello else { throw OBSWebSocketError.unexpectedMessage }
        var data: [String: Any] = ["rpcVersion": OBSConstants.rpcVersion, "eventSubscriptions": OBSConstants.noEventSubscriptions]
        if let authentication = hello.data["authentication"] as? [String: Any],
           let challenge = authentication["challenge"] as? String,
           let salt = authentication["salt"] as? String {
            data["authentication"] = Self.authentication(password: password, salt: salt, challenge: challenge)
        }
        try await send(op: OBSConstants.opIdentify, data: data)
        guard try await receive().op == OBSConstants.opIdentified else { throw OBSWebSocketError.notIdentified }
    }

    private func send(op: Int, data: [String: Any]) async throws {
        let payload = try JSONSerialization.data(withJSONObject: ["op": op, "d": data])
        try await task.send(.string(String(decoding: payload, as: UTF8.self)))
    }

    private func receive() async throws -> OBSMessage {
        let payload: Data
        switch try await task.receive() {
        case .string(let text): payload = Data(text.utf8)
        case .data(let data): payload = data
        @unknown default: throw OBSWebSocketError.unexpectedMessage
        }
        guard let object = try JSONSerialization.jsonObject(with: payload) as? [String: Any], let op = object["op"] as? Int else {
            throw OBSWebSocketError.unexpectedMessage
        }
        return OBSMessage(op: op, data: object["d"] as? [String: Any] ?? [:])
    }

    private static func authentication(password: String, salt: String, challenge: String) -> String {
        let secret = Data(SHA256.hash(data: Data((password + salt).utf8))).base64EncodedString()
        return Data(SHA256.hash(data: Data((secret + challenge).utf8))).base64EncodedString()
    }
}
