import Testing
@testable import SidePaneKit

struct ClientDisplayKeyboardTests {
    private let moreSpace = ClientDisplay(pixelWidth: 3180, pixelHeight: 2384, scale: 2)

    @Test func keepsTheVisibleTopAtTheSameWidth() {
        let cropped = moreSpace.keepingTop(fraction: 636.0 / 1192.0)
        #expect(cropped.pixelWidth == 3180)
        #expect(cropped.pixelHeight == 1272)
        #expect(cropped.isValid)
    }

    @Test func roundsDownToWholePointsAndEvenPixels() {
        let retina3 = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
        let cropped = retina3.keepingTop(fraction: 0.55)
        #expect(cropped.pixelHeight.isMultiple(of: 6))
        #expect(cropped.pixelHeight <= 726)
        #expect(cropped.isValid)
    }

    @Test func neverGoesBelowTheMinimumHeight() {
        #expect(moreSpace.keepingTop(fraction: 0.01).pixelHeight == ControlConstants.displayDimensionRange.lowerBound)
    }

    @Test func fullOrInvalidFractionKeepsTheDisplay() {
        #expect(moreSpace.keepingTop(fraction: 1) == moreSpace)
        #expect(moreSpace.keepingTop(fraction: 0) == moreSpace)
    }

    @Test func croppedDisplayGetsAVideoSizeThatFitsThePanel() {
        let cropped = moreSpace.keepingTop(fraction: 636.0 / 1192.0)
        let video = cropped.preferredVideoSize(panel: VideoSize(width: 2732, height: 2048))
        #expect(video.width == 2732)
        #expect(cropped.videoSize(requested: video) == video)
    }
}
