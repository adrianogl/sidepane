import Foundation

public struct ClipboardAssembler: Sendable {
    private var transferID: UInt32?
    private var kind = ClipboardKind.text
    private var totalLength = 0
    private var buffer = Data()

    public init() {}

    public mutating func offer(transferID: UInt32, kind: ClipboardKind, totalLength: UInt32) {
        self.transferID = transferID
        self.kind = kind
        self.totalLength = Int(totalLength)
        buffer = Data()
        buffer.reserveCapacity(Int(totalLength))
    }

    public mutating func chunk(transferID: UInt32, offset: UInt32, data: Data) -> ClipboardAssemblyResult {
        guard let current = self.transferID, current == transferID else { return .ignored }
        guard Int(offset) == buffer.count, buffer.count + data.count <= totalLength else {
            reset()
            return .discarded
        }
        buffer.append(data)
        guard buffer.count == totalLength else { return .pending }
        let item = ClipboardItem(kind: kind, data: buffer)
        reset()
        if item.kind == .text, String(data: item.data, encoding: .utf8) == nil {
            return .discarded
        }
        return .complete(item)
    }

    public mutating func reset() {
        transferID = nil
        totalLength = 0
        buffer = Data()
    }
}
