import Foundation
import Testing
@testable import SidePaneKit

struct HEVCAnnexBTests {
    private let startCode: [UInt8] = [0x00, 0x00, 0x00, 0x01]
    private let delimiter: [UInt8] = [0x46, 0x01, 0x50]
    private let vps: [UInt8] = [0x40, 0x01, 0x0C]
    private let slice: [UInt8] = [0x26, 0x01, 0xAF, 0x09]

    private func prefixed(_ units: [[UInt8]]) -> Data {
        Data(units.flatMap { unit in
            withUnsafeBytes(of: UInt32(unit.count).bigEndian, Array.init) + unit
        })
    }

    @Test func replacesLengthPrefixesWithStartCodes() throws {
        let output = try #require(HEVCAnnexB.accessUnit(fromLengthPrefixed: prefixed([vps, slice])))
        #expect([UInt8](output) == startCode + delimiter + startCode + vps + startCode + slice)
    }

    @Test func keepsExistingAccessUnitDelimiter() throws {
        let output = try #require(HEVCAnnexB.accessUnit(fromLengthPrefixed: prefixed([delimiter, slice])))
        #expect([UInt8](output) == startCode + delimiter + startCode + slice)
    }

    @Test func rejectsEmptyInput() {
        #expect(HEVCAnnexB.accessUnit(fromLengthPrefixed: Data()) == nil)
    }

    @Test func rejectsTruncatedLengthPrefix() {
        #expect(HEVCAnnexB.accessUnit(fromLengthPrefixed: prefixed([slice]) + Data([0x00, 0x00])) == nil)
    }

    @Test func rejectsLengthPastEndOfData() {
        var data = prefixed([slice])
        data[3] = 0x09
        #expect(HEVCAnnexB.accessUnit(fromLengthPrefixed: data) == nil)
    }

    @Test func rejectsZeroLengthUnit() {
        #expect(HEVCAnnexB.accessUnit(fromLengthPrefixed: Data([0x00, 0x00, 0x00, 0x00])) == nil)
    }

    @Test func rejectsHugeLength() {
        #expect(HEVCAnnexB.accessUnit(fromLengthPrefixed: Data([0xFF, 0xFF, 0xFF, 0xFF, 0x26])) == nil)
    }
}
