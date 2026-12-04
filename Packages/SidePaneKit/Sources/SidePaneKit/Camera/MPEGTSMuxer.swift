import Foundation

public struct MPEGTSMuxer: Sendable {
    private var continuityCounters: [UInt16: UInt8] = [:]
    private var firstTimestamp: UInt64?
    private var lastClockTicks: UInt64?
    private var hasSentTables = false

    public init() {}

    public mutating func datagrams(accessUnit: Data, isKeyframe: Bool, timestamp: UInt64) -> [Data] {
        var stream: [UInt8] = []
        if isKeyframe || !hasSentTables {
            stream += psiPacket(pid: MPEGTSConstants.patPID, section: Self.patSection())
            stream += psiPacket(pid: MPEGTSConstants.pmtPID, section: Self.pmtSection())
            hasSentTables = true
        }
        let clock = clockTicks(for: timestamp)
        let pts = (clock + MPEGTSConstants.presentationDelayTicks) & MPEGTSConstants.timestampMask
        stream += pesPackets(payload: Self.pesHeader(pts: pts) + [UInt8](accessUnit), pcr: clock & MPEGTSConstants.timestampMask, isKeyframe: isKeyframe)
        return stride(from: 0, to: stream.count, by: MPEGTSConstants.datagramSize).map {
            Data(stream[$0..<min($0 + MPEGTSConstants.datagramSize, stream.count)])
        }
    }

    private mutating func clockTicks(for timestamp: UInt64) -> UInt64 {
        let first = firstTimestamp ?? timestamp
        firstTimestamp = first
        let elapsed = timestamp >= first ? timestamp - first : 0
        var ticks = MPEGTSConstants.initialClockTicks + elapsed / MPEGTSConstants.nanosecondsPerSecond * MPEGTSConstants.clockRate + elapsed % MPEGTSConstants.nanosecondsPerSecond * MPEGTSConstants.clockRate / MPEGTSConstants.nanosecondsPerSecond
        if let lastClockTicks, ticks <= lastClockTicks { ticks = lastClockTicks + 1 }
        lastClockTicks = ticks
        return ticks
    }

    private mutating func psiPacket(pid: UInt16, section: [UInt8]) -> [UInt8] {
        var packet = header(pid: pid, startsUnit: true, hasAdaptation: false)
        packet.append(0x00)
        packet += section
        packet += [UInt8](repeating: MPEGTSConstants.stuffingByte, count: MPEGTSConstants.packetSize - packet.count)
        return packet
    }

    private mutating func pesPackets(payload: [UInt8], pcr: UInt64, isKeyframe: Bool) -> [UInt8] {
        var output: [UInt8] = []
        var offset = 0
        var firstFields: [UInt8]? = [MPEGTSConstants.pcrFlag | (isKeyframe ? MPEGTSConstants.randomAccessFlag : 0)] + Self.pcrBytes(pcr)
        while offset < payload.count {
            let fields = firstFields
            let capacity = MPEGTSConstants.payloadCapacity - (fields.map { $0.count + 1 } ?? 0)
            let end = min(offset + capacity, payload.count)
            output += packet(startsUnit: offset == 0, fields: fields, payload: payload[offset..<end])
            firstFields = nil
            offset = end
        }
        return output
    }

    private mutating func packet(startsUnit: Bool, fields: [UInt8]?, payload: ArraySlice<UInt8>) -> [UInt8] {
        let hasAdaptation = fields != nil || payload.count < MPEGTSConstants.payloadCapacity
        var packet = header(pid: MPEGTSConstants.videoPID, startsUnit: startsUnit, hasAdaptation: hasAdaptation)
        if hasAdaptation {
            let adaptationLength = MPEGTSConstants.payloadCapacity - 1 - payload.count
            packet.append(UInt8(adaptationLength))
            if adaptationLength > 0 {
                let body = fields ?? [0x00]
                packet += body
                packet += [UInt8](repeating: MPEGTSConstants.stuffingByte, count: adaptationLength - body.count)
            }
        }
        packet += payload
        return packet
    }

    private mutating func header(pid: UInt16, startsUnit: Bool, hasAdaptation: Bool) -> [UInt8] {
        let counter = continuityCounters[pid, default: 0]
        continuityCounters[pid] = (counter + 1) & MPEGTSConstants.continuityCounterMask
        let control = hasAdaptation ? MPEGTSConstants.adaptationAndPayloadControl : MPEGTSConstants.payloadOnlyControl
        return [
            MPEGTSConstants.syncByte,
            (startsUnit ? MPEGTSConstants.payloadUnitStartFlag : 0) | UInt8((pid & MPEGTSConstants.pidHighMask) >> 8),
            UInt8(pid & 0xFF),
            control | counter
        ]
    }

    static func patSection() -> [UInt8] {
        section(tableID: MPEGTSConstants.patTableID, tableIDExtension: MPEGTSConstants.transportStreamID, body:
            bigEndian(MPEGTSConstants.programNumber) + pid(MPEGTSConstants.pmtPID))
    }

    static func pmtSection() -> [UInt8] {
        let programInfo = pid(MPEGTSConstants.videoPID) + [MPEGTSConstants.reservedLengthBits, 0x00]
        let stream = [MPEGTSConstants.hevcStreamType] + pid(MPEGTSConstants.videoPID) + [MPEGTSConstants.reservedLengthBits, 0x00]
        return section(tableID: MPEGTSConstants.pmtTableID, tableIDExtension: MPEGTSConstants.programNumber, body: programInfo + stream)
    }

    static func pesHeader(pts: UInt64) -> [UInt8] {
        MPEGTSConstants.pesStartCode + [
            MPEGTSConstants.videoStreamID,
            0x00,
            0x00,
            MPEGTSConstants.pesMarkerFlags,
            MPEGTSConstants.pesPTSOnlyFlags,
            MPEGTSConstants.pesPTSLength
        ] + ptsBytes(pts)
    }

    static func ptsBytes(_ pts: UInt64) -> [UInt8] {
        let value = pts & MPEGTSConstants.timestampMask
        return [
            MPEGTSConstants.ptsPrefix | UInt8((value >> 29) & 0x0E),
            UInt8((value >> 22) & 0xFF),
            UInt8((value >> 14) & 0xFE) | 0x01,
            UInt8((value >> 7) & 0xFF),
            UInt8((value << 1) & 0xFE) | 0x01
        ]
    }

    static func pcrBytes(_ base: UInt64) -> [UInt8] {
        let value = base & MPEGTSConstants.timestampMask
        return [
            UInt8((value >> 25) & 0xFF),
            UInt8((value >> 17) & 0xFF),
            UInt8((value >> 9) & 0xFF),
            UInt8((value >> 1) & 0xFF),
            UInt8((value & 0x01) << 7) | MPEGTSConstants.pcrReservedBits,
            0x00
        ]
    }

    static func crc32(_ bytes: some Sequence<UInt8>) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes {
            crc ^= UInt32(byte) << 24
            for _ in 0..<8 {
                crc = crc & 0x8000_0000 != 0 ? (crc << 1) ^ MPEGTSConstants.crcPolynomial : crc << 1
            }
        }
        return crc
    }

    private static func section(tableID: UInt8, tableIDExtension: UInt16, body: [UInt8]) -> [UInt8] {
        let length = 5 + body.count + MPEGTSConstants.crcSize
        var section = [tableID, MPEGTSConstants.sectionSyntaxFlags | UInt8(length >> 8), UInt8(length & 0xFF)]
        section += bigEndian(tableIDExtension) + [MPEGTSConstants.versionCurrentNext, 0x00, 0x00]
        section += body
        let crc = crc32(section)
        section += [UInt8(crc >> 24), UInt8((crc >> 16) & 0xFF), UInt8((crc >> 8) & 0xFF), UInt8(crc & 0xFF)]
        return section
    }

    private static func pid(_ value: UInt16) -> [UInt8] {
        [MPEGTSConstants.reservedPIDBits | UInt8((value & MPEGTSConstants.pidHighMask) >> 8), UInt8(value & 0xFF)]
    }

    private static func bigEndian(_ value: UInt16) -> [UInt8] {
        [UInt8(value >> 8), UInt8(value & 0xFF)]
    }
}
