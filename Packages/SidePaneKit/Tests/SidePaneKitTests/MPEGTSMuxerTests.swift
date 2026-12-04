import Foundation
import Testing
@testable import SidePaneKit

struct MPEGTSMuxerTests {
    private struct Packet {
        let bytes: [UInt8]
        var pid: UInt16 { UInt16(bytes[1] & 0x1F) << 8 | UInt16(bytes[2]) }
        var startsUnit: Bool { bytes[1] & 0x40 != 0 }
        var hasAdaptation: Bool { bytes[3] & 0x20 != 0 }
        var hasPayload: Bool { bytes[3] & 0x10 != 0 }
        var continuityCounter: UInt8 { bytes[3] & 0x0F }
        var adaptationLength: Int { hasAdaptation ? Int(bytes[4]) : 0 }
        var payload: ArraySlice<UInt8> { bytes[(hasAdaptation ? 5 + adaptationLength : 4)...] }
        var section: [UInt8] {
            let pointer = Int(payload.first ?? 0)
            let start = payload.startIndex + 1 + pointer
            let length = Int(bytes[start + 1] & 0x0F) << 8 | Int(bytes[start + 2])
            return Array(bytes[start..<start + 3 + length])
        }
    }

    private func packets(_ datagrams: [Data]) -> [Packet] {
        datagrams.flatMap { datagram in
            let bytes = [UInt8](datagram)
            return stride(from: 0, to: bytes.count, by: 188).map { Packet(bytes: Array(bytes[$0..<min($0 + 188, bytes.count)])) }
        }
    }

    private func frame(_ size: Int) -> Data {
        Data((0..<size).map { UInt8(truncatingIfNeeded: $0) })
    }

    private func videoPayload(_ packets: [Packet]) -> [UInt8] {
        packets.filter { $0.pid == MPEGTSConstants.videoPID }.flatMap { $0.payload }
    }

    @Test func everyPacketIs188BytesWithSyncByte() {
        var muxer = MPEGTSMuxer()
        for size in [1, 170, 176, 177, 360, 5_000] {
            let datagrams = muxer.datagrams(accessUnit: frame(size), isKeyframe: size == 1, timestamp: UInt64(size) * 1_000_000)
            for datagram in datagrams {
                #expect(datagram.count % 188 == 0)
                #expect(datagram.count <= MPEGTSConstants.datagramSize)
            }
            for packet in packets(datagrams) {
                #expect(packet.bytes.count == 188)
                #expect(packet.bytes[0] == 0x47)
            }
        }
    }

    @Test func groupsPacketsIntoDatagramsOfSeven() {
        var muxer = MPEGTSMuxer()
        let datagrams = muxer.datagrams(accessUnit: frame(5_000), isKeyframe: true, timestamp: 0)
        #expect(datagrams.dropLast().allSatisfy { $0.count == 1_316 })
        #expect(packets(datagrams).count == 2 + 28)
    }

    @Test func sendsTablesFirstAndBeforeEveryKeyframe() {
        var muxer = MPEGTSMuxer()
        let first = packets(muxer.datagrams(accessUnit: frame(100), isKeyframe: false, timestamp: 0))
        #expect(first.map(\.pid).prefix(2) == [MPEGTSConstants.patPID, MPEGTSConstants.pmtPID])
        let delta = packets(muxer.datagrams(accessUnit: frame(100), isKeyframe: false, timestamp: 33_000_000))
        #expect(delta.allSatisfy { $0.pid == MPEGTSConstants.videoPID })
        let key = packets(muxer.datagrams(accessUnit: frame(100), isKeyframe: true, timestamp: 66_000_000))
        #expect(key.map(\.pid) == [MPEGTSConstants.patPID, MPEGTSConstants.pmtPID, MPEGTSConstants.videoPID])
    }

    @Test func patAndPMTCarryValidCRC() {
        var muxer = MPEGTSMuxer()
        let all = packets(muxer.datagrams(accessUnit: frame(10), isKeyframe: true, timestamp: 0))
        let pat = all[0].section
        let pmt = all[1].section
        #expect(MPEGTSMuxer.crc32(pat) == 0)
        #expect(MPEGTSMuxer.crc32(pmt) == 0)
        #expect(pat == [0x00, 0xB0, 0x0D, 0x00, 0x01, 0xC1, 0x00, 0x00, 0x00, 0x01, 0xF0, 0x00] + pat.suffix(4))
        #expect(pmt[0] == 0x02)
        #expect(Array(pmt[8...16]) == [0xE1, 0x00, 0xF0, 0x00, 0x24, 0xE1, 0x00, 0xF0, 0x00])
    }

    @Test func crcMatchesMPEG2CheckValue() {
        #expect(MPEGTSMuxer.crc32(Array("123456789".utf8)) == 0x0376_E6E7)
    }

    @Test func encodesPTSIn90kHz() {
        #expect(MPEGTSMuxer.ptsBytes(0) == [0x21, 0x00, 0x01, 0x00, 0x01])
        #expect(MPEGTSMuxer.ptsBytes(0x1_FFFF_FFFF) == [0x2F, 0xFF, 0xFF, 0xFF, 0xFF])
        #expect(MPEGTSMuxer.ptsBytes(90_000) == [0x21, 0x00, 0x05, 0xBF, 0x21])
    }

    @Test func derivesPTSFromTimestampDifference() {
        var muxer = MPEGTSMuxer()
        let start: UInt64 = 5_000_000_000
        let first = videoPayload(packets(muxer.datagrams(accessUnit: frame(10), isKeyframe: true, timestamp: start)))
        let second = videoPayload(packets(muxer.datagrams(accessUnit: frame(10), isKeyframe: false, timestamp: start + 1_000_000_000)))
        let base = MPEGTSConstants.initialClockTicks + MPEGTSConstants.presentationDelayTicks
        #expect(Array(first[0..<9]) == [0x00, 0x00, 0x01, 0xE0, 0x00, 0x00, 0x84, 0x80, 0x05])
        #expect(Array(first[9..<14]) == MPEGTSMuxer.ptsBytes(base))
        #expect(Array(second[9..<14]) == MPEGTSMuxer.ptsBytes(base + 90_000))
        #expect(Array(first[14...]) == [UInt8](frame(10)))
    }

    @Test func keepsPTSIncreasingForRepeatedTimestamps() {
        var muxer = MPEGTSMuxer()
        let first = videoPayload(packets(muxer.datagrams(accessUnit: frame(10), isKeyframe: true, timestamp: 100)))
        let second = videoPayload(packets(muxer.datagrams(accessUnit: frame(10), isKeyframe: false, timestamp: 100)))
        let base = MPEGTSConstants.initialClockTicks + MPEGTSConstants.presentationDelayTicks
        #expect(Array(first[9..<14]) == MPEGTSMuxer.ptsBytes(base))
        #expect(Array(second[9..<14]) == MPEGTSMuxer.ptsBytes(base + 1))
    }

    @Test func firstVideoPacketCarriesPCRAndRandomAccess() {
        var muxer = MPEGTSMuxer()
        let video = packets(muxer.datagrams(accessUnit: frame(1_000), isKeyframe: true, timestamp: 0)).filter { $0.pid == MPEGTSConstants.videoPID }
        #expect(video[0].startsUnit)
        #expect(video[0].adaptationLength == 7)
        #expect(video[0].bytes[5] == 0x50)
        #expect(Array(video[0].bytes[6..<12]) == MPEGTSMuxer.pcrBytes(MPEGTSConstants.initialClockTicks))
        #expect(video.dropFirst().allSatisfy { !$0.startsUnit })
        let delta = packets(muxer.datagrams(accessUnit: frame(10), isKeyframe: false, timestamp: 1)).first
        #expect(delta?.bytes[5] == 0x10)
    }

    @Test func encodesPCRBase() {
        #expect(MPEGTSMuxer.pcrBytes(0) == [0x00, 0x00, 0x00, 0x00, 0x7E, 0x00])
        #expect(MPEGTSMuxer.pcrBytes(0x1_FFFF_FFFF) == [0xFF, 0xFF, 0xFF, 0xFF, 0xFE, 0x00])
    }

    @Test func continuityCounterIncrementsPerPIDAndWraps() {
        var muxer = MPEGTSMuxer()
        var all: [Packet] = []
        for index in 0..<10 {
            all += packets(muxer.datagrams(accessUnit: frame(400), isKeyframe: index % 3 == 0, timestamp: UInt64(index) * 33_000_000))
        }
        for pid in [MPEGTSConstants.patPID, MPEGTSConstants.pmtPID, MPEGTSConstants.videoPID] {
            let counters = all.filter { $0.pid == pid }.map(\.continuityCounter)
            #expect(counters.count > 1)
            #expect(counters.enumerated().allSatisfy { $0.element == UInt8($0.offset % 16) })
        }
        #expect(all.allSatisfy { $0.hasPayload })
    }

    @Test func stuffsLastPacketThroughAdaptationField() {
        for size in [1, 2, 160, 168, 169, 170, 176, 177, 359, 360, 361] {
            var muxer = MPEGTSMuxer()
            let video = packets(muxer.datagrams(accessUnit: frame(size), isKeyframe: false, timestamp: 0)).filter { $0.pid == MPEGTSConstants.videoPID }
            let payload = video.flatMap { $0.payload }
            #expect(payload.count == 14 + size)
            #expect(Array(payload.suffix(size)) == [UInt8](frame(size)))
            let last = video[video.count - 1]
            if video.count > 1, last.hasAdaptation, last.adaptationLength > 1 {
                #expect(last.bytes[5] == 0x00)
                #expect(last.bytes[6..<(5 + last.adaptationLength)].allSatisfy { $0 == 0xFF })
            }
        }
    }
}
