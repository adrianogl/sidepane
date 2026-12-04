import Testing
@testable import SidePaneKit

@Suite struct ClientDisplayTests {
    private let landscape = ClientDisplay(pixelWidth: 2732, pixelHeight: 2048, scale: 2)
    private let portrait = ClientDisplay(pixelWidth: 2048, pixelHeight: 2732, scale: 2)

    @Test func orientationFollowsWidthAndHeight() {
        #expect(landscape.orientation == .landscape)
        #expect(portrait.orientation == .portrait)
        #expect(ClientDisplay(pixelWidth: 1000, pixelHeight: 1000, scale: 1).orientation == .landscape)
    }

    @Test func orientationFromSizeTreatsSquareAsLandscape() {
        #expect(DisplayOrientation(width: 1024, height: 1366) == .portrait)
        #expect(DisplayOrientation(width: 1366, height: 1024) == .landscape)
        #expect(DisplayOrientation(width: 800, height: 800) == .landscape)
        #expect(DisplayOrientation(width: 799.5, height: 800) == .portrait)
    }

    @Test func orientedSwapsOnlyWhenNeeded() {
        #expect(landscape.oriented(.portrait) == portrait)
        #expect(portrait.oriented(.landscape) == landscape)
        #expect(landscape.oriented(.landscape) == landscape)
        #expect(portrait.oriented(.portrait) == portrait)
        #expect(landscape.oriented(.portrait).oriented(.landscape) == landscape)
    }

    @Test func squareDisplayNeverSwaps() {
        let square = ClientDisplay(pixelWidth: 1000, pixelHeight: 1000, scale: 1)
        #expect(square.oriented(.portrait) == square)
        #expect(square.panel == square)
    }

    @Test func panelIsLandscapeForBothOrientations() {
        #expect(landscape.panel == landscape)
        #expect(portrait.panel == landscape)
        #expect(portrait.panel.scale == 2)
    }

    @Test func streamSizeIsTwiceThePointsFromScaleTwoUp() {
        let phoneDefault = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
        let phoneMoreSpace = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 2)
        #expect(phoneDefault.streamWidth == 1912 && phoneDefault.streamHeight == 880)
        #expect(phoneDefault.pointWidth == 956 && phoneDefault.pointHeight == 440)
        #expect(phoneMoreSpace.streamWidth == 2868 && phoneMoreSpace.streamHeight == 1320)
        #expect(phoneMoreSpace.pointWidth == 1434 && phoneMoreSpace.pointHeight == 660)
        #expect(landscape.streamWidth == 2732 && landscape.streamHeight == 2048)
        let plain = ClientDisplay(pixelWidth: 1280, pixelHeight: 720, scale: 1)
        #expect(plain.streamWidth == 1280 && plain.streamHeight == 720)
    }

    @Test func phonePanelIsValidAtScaleTwoAndThree() {
        #expect(ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3).isValid)
        #expect(ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 2).isValid)
    }

    @Test func resolvingFindsTheDisplayBehindAStreamSize() {
        let phoneDefault = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
        let phoneMoreSpace = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 2)
        #expect(phoneDefault.resolving(streamWidth: 1912, streamHeight: 880) == phoneDefault)
        #expect(phoneDefault.resolving(streamWidth: 2868, streamHeight: 1320) == phoneMoreSpace)
        #expect(phoneMoreSpace.resolving(streamWidth: 1912, streamHeight: 880) == phoneDefault)
        #expect(landscape.resolving(streamWidth: 2048, streamHeight: 2732) == portrait)
        #expect(landscape.resolving(streamWidth: 1000, streamHeight: 800) == ClientDisplay(pixelWidth: 1000, pixelHeight: 800, scale: 2))
    }
}
