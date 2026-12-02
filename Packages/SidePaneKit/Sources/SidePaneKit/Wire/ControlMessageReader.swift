import Foundation

struct ControlMessageReader {
    private let bytes: Data
    private var offset = 0

    init(_ data: Data) {
        bytes = Data(data)
    }

    var isAtEnd: Bool { offset == bytes.count }

    mutating func read<Value: FixedWidthInteger>() throws -> Value {
        let chunk = try take(MemoryLayout<Value>.size)
        return chunk.reduce(Value(0)) { ($0 << 8) | Value($1) }
    }

    mutating func readBool() throws -> Bool {
        let raw: UInt8 = try read()
        switch raw {
        case 0: return false
        case 1: return true
        default: throw ControlMessageError.invalidBool(raw)
        }
    }

    mutating func readFloat() throws -> Float {
        let bits: UInt32 = try read()
        return Float(bitPattern: bits)
    }

    mutating func readUUID() throws -> UUID {
        let chunk = Array(try take(16))
        return UUID(uuid: (
            chunk[0], chunk[1], chunk[2], chunk[3], chunk[4], chunk[5], chunk[6], chunk[7],
            chunk[8], chunk[9], chunk[10], chunk[11], chunk[12], chunk[13], chunk[14], chunk[15]
        ))
    }

    mutating func readData() throws -> Data {
        let length: UInt16 = try read()
        return Data(try take(Int(length)))
    }

    mutating func readString() throws -> String {
        let raw = try readData()
        guard let value = String(data: raw, encoding: .utf8) else { throw ControlMessageError.invalidUTF8 }
        return value
    }

    private mutating func take(_ count: Int) throws -> Data {
        guard bytes.count - offset >= count else { throw ControlMessageError.truncated }
        let chunk = bytes[offset ..< offset + count]
        offset += count
        return chunk
    }
}
