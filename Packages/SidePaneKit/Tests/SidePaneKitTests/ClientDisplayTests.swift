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
}
