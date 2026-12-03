import Foundation

public enum ProbeDatagram {
    public static func make(phaseIndex: UInt8, sequence: UInt32) -> Data {
        var data = ProbeConstants.magic
        data.append(phaseIndex)
        withUnsafeBytes(of: sequence.bigEndian) { data.append(contentsOf: $0) }
        data.append(Data(count: WireConstants.maxDatagramSize - data.count))
        return data
    }

    public static func parse(_ data: Data) -> (phaseIndex: UInt8, sequence: UInt32)? {
        guard data.count >= ProbeConstants.headerSize, data.prefix(ProbeConstants.magic.count) == ProbeConstants.magic else { return nil }
        let bytes = Array(data.prefix(ProbeConstants.headerSize))
        let sequence = bytes[5...8].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        return (bytes[4], sequence)
    }
}
