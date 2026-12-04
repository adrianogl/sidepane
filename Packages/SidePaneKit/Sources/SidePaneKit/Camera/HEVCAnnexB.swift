import Foundation

public enum HEVCAnnexB {
    public static func accessUnit(fromLengthPrefixed data: Data) -> Data? {
        let bytes = [UInt8](data)
        var units: [Range<Int>] = []
        var offset = 0
        while offset < bytes.count {
            guard offset + HEVCAnnexBConstants.nalLengthSize <= bytes.count else { return nil }
            let length = bytes[offset..<offset + HEVCAnnexBConstants.nalLengthSize].reduce(0) { $0 << 8 | Int($1) }
            let start = offset + HEVCAnnexBConstants.nalLengthSize
            guard length > 0, length <= bytes.count - start else { return nil }
            units.append(start..<start + length)
            offset = start + length
        }
        guard let first = units.first else { return nil }
        var output: [UInt8] = []
        output.reserveCapacity(bytes.count + HEVCAnnexBConstants.startCode.count + HEVCAnnexBConstants.accessUnitDelimiter.count)
        if nalType(bytes[first.lowerBound]) != HEVCAnnexBConstants.accessUnitDelimiterType {
            output += HEVCAnnexBConstants.startCode
            output += HEVCAnnexBConstants.accessUnitDelimiter
        }
        for unit in units {
            output += HEVCAnnexBConstants.startCode
            output += bytes[unit]
        }
        return Data(output)
    }

    static func nalType(_ header: UInt8) -> UInt8 {
        (header >> HEVCAnnexBConstants.nalTypeShift) & HEVCAnnexBConstants.nalTypeMask
    }
}
