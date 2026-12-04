import Foundation

public struct ClipboardTransfer: Sendable {
    public let transferID: UInt32
    private let kind: ClipboardKind
    private let data: Data
    private var offset = 0
    private var hasOffered = false

    public init(item: ClipboardItem, transferID: UInt32) {
        self.transferID = transferID
        kind = item.kind
        data = Data(item.data)
    }

    public mutating func next() -> ControlMessage? {
        guard hasOffered else {
            hasOffered = true
            return .clipboardOffer(transferID: transferID, kind: kind, totalLength: UInt32(data.count))
        }
        guard offset < data.count else { return nil }
        let end = min(offset + ClipboardConstants.chunkByteCount, data.count)
        let chunk = data.subdata(in: offset..<end)
        let chunkOffset = UInt32(offset)
        offset = end
        return .clipboardChunk(transferID: transferID, offset: chunkOffset, data: chunk)
    }
}
