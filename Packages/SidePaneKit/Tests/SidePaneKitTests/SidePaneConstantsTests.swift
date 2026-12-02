import Testing
@testable import SidePaneKit

@Test func bonjourServiceTypeMatchesInfoPlist() {
    #expect(SidePaneConstants.bonjourServiceType == "_sidepane._tcp")
    #expect(SidePaneConstants.protocolVersion == 1)
}
