import Foundation

public struct ClipboardEchoGuard: Sendable, Equatable {
    public private(set) var handledChangeCount: Int?
    public private(set) var syncedDigest: Data?

    public init(handledChangeCount: Int? = nil) {
        self.handledChangeCount = handledChangeCount
    }

    public func isHandled(changeCount: Int) -> Bool {
        changeCount == handledChangeCount
    }

    public func shouldSend(changeCount: Int, digest: Data) -> Bool {
        !isHandled(changeCount: changeCount) && digest != syncedDigest
    }

    public mutating func markApplied(changeCount: Int, digest: Data) {
        handledChangeCount = changeCount
        syncedDigest = digest
    }

    public mutating func markSent(changeCount: Int, digest: Data) {
        handledChangeCount = changeCount
        syncedDigest = digest
    }

    public mutating func markHandled(changeCount: Int) {
        handledChangeCount = changeCount
    }
}
