import Foundation

public enum ControlFraming {
    public static func frame(_ payload: Data) -> Data {
        precondition(payload.count <= ControlConstants.maxFrameLength)
        var framed = Data(capacity: ControlConstants.lengthPrefixByteCount + payload.count)
        withUnsafeBytes(of: UInt32(payload.count).bigEndian) { framed.append(contentsOf: $0) }
        framed.append(payload)
        return framed
    }
}
