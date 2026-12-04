import CryptoKit
import Foundation

public struct ClipboardItem: Sendable, Equatable {
    public let kind: ClipboardKind
    public let data: Data

    public init(kind: ClipboardKind, data: Data) {
        self.kind = kind
        self.data = data
    }

    public var digest: Data {
        var hasher = SHA256()
        hasher.update(data: Data([kind.rawValue]))
        hasher.update(data: data)
        return Data(hasher.finalize())
    }
}
