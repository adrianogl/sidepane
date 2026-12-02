import Foundation

public struct ControlDeframer: Sendable {
    private var buffer = Data()

    public init() {}

    public mutating func append(_ data: Data) throws -> [Data] {
        buffer.append(data)
        var frames: [Data] = []
        while buffer.count >= ControlConstants.lengthPrefixByteCount {
            let length = Int(buffer.prefix(ControlConstants.lengthPrefixByteCount).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
            guard length <= ControlConstants.maxFrameLength else { throw ControlMessageError.frameTooLarge(length) }
            let frameEnd = ControlConstants.lengthPrefixByteCount + length
            guard buffer.count >= frameEnd else { break }
            frames.append(Data(buffer.dropFirst(ControlConstants.lengthPrefixByteCount).prefix(length)))
            buffer = Data(buffer.dropFirst(frameEnd))
        }
        return frames
    }
}
