import Foundation
import Testing
@testable import SidePaneKit

@Test func bonjourServiceTypeMatchesInfoPlist() {
    #expect(SidePaneConstants.bonjourServiceType == "_sidepane._tcp")
    #expect(SidePaneConstants.protocolVersion == 26)
    #expect(SidePaneConstants.displayChangeTimeout == .seconds(5))
}

@Test func fingerprintIsSixteenLowercaseHexCharacters() {
    let fingerprint = HostFingerprint.make(publicKey: Data(repeating: 7, count: 32))
    #expect(fingerprint.count == 16)
    #expect(fingerprint == fingerprint.lowercased())
    #expect(fingerprint != HostFingerprint.make(publicKey: Data(repeating: 8, count: 32)))
}
