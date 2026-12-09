import Foundation
import Testing
@testable import SidePaneKit

@Suite struct VideoSizeTests {
    private let moreSpace = ClientDisplay(pixelWidth: 3180, pixelHeight: 2384, scale: 2)
    private let moreSpacePortrait = ClientDisplay(pixelWidth: 2384, pixelHeight: 3180, scale: 2)
    private let airPanel = VideoSize(width: 2732, height: 2048)
    private let airPanelPortrait = VideoSize(width: 2048, height: 2732)

    @Test func preferredVideoSizeShrinksToThePanel() {
        #expect(moreSpace.preferredVideoSize(panel: airPanel) == airPanel)
        #expect(moreSpace.preferredVideoSize(panel: airPanelPortrait) == airPanel)
    }

    @Test func preferredVideoSizeFollowsPortrait() {
        #expect(moreSpacePortrait.preferredVideoSize(panel: airPanel) == airPanelPortrait)
    }

    @Test func preferredVideoSizeIsUnspecifiedWithoutAKnownPanel() {
        #expect(moreSpace.preferredVideoSize(panel: nil) == .unspecified)
        #expect(moreSpace.preferredVideoSize(panel: .unspecified) == .unspecified)
    }

    @Test func preferredVideoSizeIsUnspecifiedWhenThePanelIsNotSmaller() {
        let native = ClientDisplay(pixelWidth: 2732, pixelHeight: 2048, scale: 2)
        #expect(native.preferredVideoSize(panel: airPanel) == .unspecified)
        #expect(native.preferredVideoSize(panel: VideoSize(width: 3180, height: 2384)) == .unspecified)
    }

    @Test func preferredVideoSizeIsUnspecifiedWhenTheAspectDiffers() {
        #expect(moreSpace.preferredVideoSize(panel: VideoSize(width: 2732, height: 1536)) == .unspecified)
    }

    @Test func validRequestIsUsedForTheVideo() {
        #expect(moreSpace.videoSize(requested: airPanel) == airPanel)
        #expect(moreSpacePortrait.videoSize(requested: airPanelPortrait) == airPanelPortrait)
    }

    @Test(arguments: [
        VideoSize.unspecified,
        VideoSize(width: 3182, height: 2386),
        VideoSize(width: 4000, height: 3000),
        VideoSize(width: 2731, height: 2048),
        VideoSize(width: 2732, height: 2047),
        VideoSize(width: 2048, height: 2732),
        VideoSize(width: 2732, height: 1536),
        VideoSize(width: 318, height: 238),
        VideoSize(width: 0, height: 2048),
    ])
    func invalidRequestFallsBackToTheStream(_ requested: VideoSize) {
        #expect(moreSpace.videoSize(requested: requested) == moreSpace.streamSize)
    }

    @Test func streamSizeMatchesStreamDimensions() {
        #expect(moreSpace.streamSize == VideoSize(width: 3180, height: 2384))
        #expect(ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3).streamSize == VideoSize(width: 1912, height: 880))
    }

    @Test func helloCarriesVideoSizeLast() throws {
        let message = ControlMessage.hello(
            protocolVersion: 19, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9,
            display: moreSpace, isAutomatic: false, role: .screen, video: airPanel
        )
        let encoded = message.encoded()
        #expect(encoded.suffix(11) == Data([0x0C, 0x6C, 0x09, 0x50, 0x02, 0x00, 0x00, 0x0A, 0xAC, 0x08, 0x00]))
        #expect(try ControlMessage(decoding: encoded) == message)
    }

    @Test func helloWithoutVideoSizeIsTruncated() {
        let encoded = ControlMessage.hello(
            protocolVersion: 19, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9,
            display: moreSpace, isAutomatic: false, role: .screen, video: airPanel
        ).encoded()
        #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: encoded.dropLast(4)) }
    }

    @Test func helloAckCarriesDisplayThenVideo() throws {
        let message = ControlMessage.helloAck(hostNonce: Data(), hostFingerprint: "", displayWidth: 3180, displayHeight: 2384, video: airPanel)
        let encoded = message.encoded()
        #expect(encoded == Data([0x06, 0x00, 0x00, 0x00, 0x00, 0x0C, 0x6C, 0x09, 0x50, 0x0A, 0xAC, 0x08, 0x00]))
        #expect(try ControlMessage(decoding: encoded) == message)
    }

    @Test func displayChangeMessagesCarryVideoSizeLast() throws {
        let change = ControlMessage.displayChange(sequence: 3, display: moreSpacePortrait, video: airPanelPortrait)
        #expect(change.encoded() == Data([0x1A, 0x00, 0x03, 0x09, 0x50, 0x0C, 0x6C, 0x02, 0x08, 0x00, 0x0A, 0xAC]))
        #expect(try ControlMessage(decoding: change.encoded()) == change)
        let changed = ControlMessage.displayChanged(sequence: 3, displayWidth: 2384, displayHeight: 3180, video: airPanelPortrait)
        #expect(changed.encoded() == Data([0x1B, 0x00, 0x03, 0x09, 0x50, 0x0C, 0x6C, 0x08, 0x00, 0x0A, 0xAC]))
        #expect(try ControlMessage(decoding: changed.encoded()) == changed)
    }

    @Test func decoderKeepsAnInvalidVideoSizeForTheHostToReject() throws {
        let message = ControlMessage.displayChange(sequence: 1, display: moreSpace, video: VideoSize(width: 9999, height: 1))
        #expect(try ControlMessage(decoding: message.encoded()) == message)
    }

    @Test func appliedDisplayResolvesFromDisplaySizeWhenVideoIsSmaller() {
        var tracker = DisplayChangeTracker()
        let start = ContinuousClock.Instant.now
        _ = tracker.reset(current: moreSpace, now: start)
        let request = tracker.want(moreSpacePortrait, now: start)
        #expect(request?.display == moreSpacePortrait)
        let outcome = tracker.received(sequence: 1, width: moreSpacePortrait.streamWidth, height: moreSpacePortrait.streamHeight, now: start)
        #expect(outcome == .applied(moreSpacePortrait, next: nil))
        #expect(moreSpace.resolving(streamWidth: 3180, streamHeight: 2384) == moreSpace)
    }
}
