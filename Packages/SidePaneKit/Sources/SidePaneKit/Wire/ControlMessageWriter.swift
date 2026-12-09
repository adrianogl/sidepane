import Foundation

struct ControlMessageWriter {
    private(set) var data = Data()

    mutating func write<Value: FixedWidthInteger>(_ value: Value) {
        withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }

    mutating func write(_ value: Bool) {
        write(UInt8(value ? 1 : 0))
    }

    mutating func write(_ value: Float) {
        write(value.bitPattern)
    }

    mutating func write(_ value: UUID) {
        withUnsafeBytes(of: value.uuid) { data.append(contentsOf: $0) }
    }

    mutating func write(_ value: VideoSize) {
        write(value.width)
        write(value.height)
    }

    mutating func write(_ value: String) {
        write(Data(value.utf8))
    }

    mutating func write(_ value: Data) {
        precondition(value.count <= ControlConstants.maxFieldLength)
        write(UInt16(value.count))
        data.append(value)
    }
}
