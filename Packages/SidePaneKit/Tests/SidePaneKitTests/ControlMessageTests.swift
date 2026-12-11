import Foundation
import Testing
@testable import SidePaneKit

private let ipadAir13 = ClientDisplay(pixelWidth: 2732, pixelHeight: 2048, scale: 2)

private let sampleMessages: [ControlMessage] = [
    .pairRequest(deviceID: UUID(), deviceName: "iPad da Thaís", publicKey: Data(repeating: 7, count: 32), commitment: Data(repeating: 8, count: 32)),
    .pairResponse(hostName: "Mac mini", publicKey: Data(repeating: 9, count: 32), hostPairNonce: Data(repeating: 10, count: 32)),
    .pairReveal(clientPairNonce: Data(repeating: 11, count: 32)),
    .pairConfirm(accepted: true),
    .pairConfirm(accepted: false),
    .hello(protocolVersion: 3, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(repeating: 3, count: 32), videoPort: 50_123, display: ipadAir13, isAutomatic: true, role: .screen),
    .hello(protocolVersion: 3, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 1, display: ClientDisplay(pixelWidth: 2360, pixelHeight: 1640, scale: 2), isAutomatic: false, role: .screen),
    .helloAck(hostNonce: Data(repeating: 4, count: 32), hostFingerprint: "633a0d387f11b26c", displayWidth: 2732, displayHeight: 2048),
    .ping(clientTime: 123_456_789_012),
    .pong(clientTime: .max, hostTime: 42),
    .keyframeRequest,
    .input(InputEvent(kind: .touchDown, x: 0.25, y: 0.75, timestamp: 1)),
    .input(InputEvent(kind: .scroll, x: 0.5, y: 0.5, deltaX: -12.5, deltaY: 33.25, timestamp: 99)),
    .input(InputEvent(kind: .secondaryClick, x: 1, y: 0, timestamp: .max)),
    .input(InputEvent(kind: .magnify, x: 0.4, y: 0.6, deltaX: -0.125, timestamp: 5)),
    .input(InputEvent(kind: .rotate, x: 0.4, y: 0.6, deltaX: 12.5, timestamp: 6)),
    .input(InputEvent(kind: .gestureEnd, x: 0.4, y: 0.6, timestamp: 7)),
    .input(InputEvent(kind: .spaceSwipe, x: 0.5, y: 0.5, deltaX: -1, timestamp: 8)),
    .input(InputEvent(kind: .pencilDown, x: 0.3, y: 0.7, timestamp: 9, pencil: PencilState(pressure: 0, tiltX: -32767, tiltY: 32767, rotation: 0, flags: []))),
    .input(InputEvent(kind: .pencilMove, x: 0.3, y: 0.7, timestamp: 10, pencil: PencilState(pressure: .max, tiltX: 32767, tiltY: -32767, rotation: .max, flags: [.hovering]))),
    .input(InputEvent(kind: .pencilUp, x: 1, y: 1, timestamp: .max, pencil: PencilState(pressure: 1234, tiltX: 0, tiltY: 0, rotation: 32768, flags: [.hovering, .leavesProximity]))),
    .bye(.closing),
    .bye(.unknownDevice),
    .bye(.unsupportedVersion),
    .bye(.displayUnavailable),
    .bye(.replaced),
    .bye(.busy, deviceName: "iPhone"),
    .bye(.busy),
    .bye(.ended),
    .lossReport(received: 60, lost: 0),
    .lossReport(received: 0, lost: 3),
    .lossReport(received: .max, lost: .max),
    .key(usage: 0x04, isDown: true),
    .key(usage: 0xE3, isDown: false),
    .nack(frameID: 7, fragments: []),
    .nack(frameID: .max, fragments: [0, 3, 675]),
    .hostDetails(modelName: "Mac mini", tailscaleName: "mac-mini.tail0000.ts.net", artwork: Data(repeating: 5, count: 60_000)),
    .hostDetails(modelName: "", tailscaleName: "", artwork: Data()),
    .cameraOn(videoPort: 50_124),
    .cameraOn(videoPort: .max),
    .cameraOff,
    .cameraStatus(.off),
    .cameraStatus(.requested),
    .cameraStatus(.on),
    .cameraStatus(.denied),
    .cameraStatus(.unavailable),
    .cameraKeyframeRequest,
    .audioRequest(enabled: true),
    .audioRequest(enabled: false),
    .audioStatus(enabled: true, port: 50_125),
    .audioStatus(enabled: false, port: 0),
    .audioUnavailable,
    .clipboardOffer(transferID: 1, kind: .text, totalLength: 1),
    .clipboardOffer(transferID: .max, kind: .png, totalLength: UInt32(ClipboardConstants.maxImageByteCount)),
    .clipboardOffer(transferID: 7, kind: .jpeg, totalLength: 5_000_000),
    .clipboardChunk(transferID: 1, offset: 0, data: Data([0x41])),
    .clipboardSync(enabled: true),
    .clipboardSync(enabled: false),
    .displayChange(sequence: 1, display: ClientDisplay(pixelWidth: 2048, pixelHeight: 2732, scale: 2)),
    .displayChange(sequence: .max, display: ipadAir13),
    .displayChanged(sequence: 0x0102, displayWidth: 2048, displayHeight: 2732),
    .displayChanged(sequence: 0, displayWidth: 2732, displayHeight: 2048),
    .micOn(port: 52_001),
    .micOn(port: .max),
    .micOff(reason: .stopped),
    .micOff(reason: .blackHoleMissing),
    .micOff(reason: .outputFailed),
    .micStatus(.off),
    .micStatus(.requested),
    .micStatus(.on),
    .micStatus(.denied),
    .micStatus(.unavailable),
    .text("a"),
    .text("Olá, ção 🇧🇷"),
    .text(String(repeating: "x", count: ControlConstants.maxTextByteCount)),
    .hostSettings(HostSettings(silencesDisplays: true, sharesClipboard: false, quality: .auto, isAirDropOn: false, isUniversalControlOn: true, otherDeviceNames: ["iPhone", "iPad mini"])),
    .hostSettings(HostSettings(silencesDisplays: false, sharesClipboard: true, quality: .sharp, isAirDropOn: true, isUniversalControlOn: false, otherDeviceNames: [])),
    .changeHostSetting(.silencesDisplays(true)),
    .changeHostSetting(.sharesClipboard(false)),
    .changeHostSetting(.quality(.smooth)),
    .changeHostSetting(.quality(.sharp)),
    .openMacSettings(.airDrop),
    .openMacSettings(.displays),
    .appUsageRequest,
    .appUsage([]),
    .appUsage([
        AppUsage(pid: 812, name: "Google Chrome", cpuPercent: 148.5, memoryBytes: 3_200_000_000),
        AppUsage(pid: .max, name: "Xcode", cpuPercent: 0, memoryBytes: .max),
    ]),
    .appIcon(pid: 812, icon: Data(repeating: 1, count: ControlConstants.maxAppIconByteCount)),
    .appIcon(pid: -1, icon: Data()),
    .quitApp(pid: 812),
    .quitApp(pid: -1),
    .forgetOtherDevices,
    .mediaUsage(.idle),
    .mediaUsage(MacMediaUsage(
        micApps: ["Zoom", "Google Chrome"],
        otherMicApps: [DeviceApp(app: "FaceTime", device: "Microfone do MacBook Pro")],
        isBlackHoleDefaultInput: true,
        defaultInputName: "BlackHole 2ch",
        outputApps: ["Spotify", "Safari"],
        otherOutputApps: [DeviceApp(app: "Zoom", device: "Alto-falantes do MacBook Pro")]
    )),
    .useMicAsMacDefault,
    .secretText("a"),
    .secretText("Sénha çom $ímbolos!"),
    .secretText(String(repeating: "x", count: ControlConstants.maxSecretTextCharacters)),
    .secretTextResult(.typed),
    .secretTextResult(.noSecureField),
    .secretTextResult(.unsupportedCharacter),
    .hostStats(HostStreamStats(framesPerSecond: 59.5, targetFrameRate: 60, targetBitRate: 40_000_000, encodeP50Micros: 9_000, encodeP95Micros: 14_000, encoderSkipsPerSecond: 0, retransmitPercent: 1.5, sendDropsPerSecond: 0, macCPUPercent: 97.5, memoryUsedBytes: 22 << 30, memoryTotalBytes: 24 << 30, memoryPressure: .critical)),
]

@Suite struct ControlMessageTests {
    @Test(arguments: sampleMessages)
    func roundTrips(_ message: ControlMessage) throws {
        #expect(try ControlMessage(decoding: message.encoded()) == message)
    }

    @Test(arguments: InputEvent.Kind.allCases)
    func everyInputKindRoundTrips(_ kind: InputEvent.Kind) throws {
        let message = ControlMessage.input(InputEvent(kind: kind, x: 0.1, y: 0.9, deltaX: 1, deltaY: -1, timestamp: 7))
        #expect(try ControlMessage(decoding: message.encoded()) == message)
    }

    @Test(arguments: sampleMessages)
    func truncatedInputThrows(_ message: ControlMessage) {
        let encoded = message.encoded()
        for length in 0..<encoded.count {
            #expect(throws: ControlMessageError.self) { try ControlMessage(decoding: encoded.prefix(length)) }
        }
    }

    @Test func emptyInputIsTruncated() {
        #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: Data()) }
    }

    @Test func unknownTypeThrows() {
        #expect(throws: ControlMessageError.unknownType(0xEE)) { try ControlMessage(decoding: Data([0xEE])) }
    }

    @Test(arguments: InputEvent.Kind.allCases)
    func everyInputKindHasExpectedPayloadSize(_ kind: InputEvent.Kind) {
        let encoded = ControlMessage.input(InputEvent(kind: kind, x: 0.5, y: 0.5, deltaX: 0.1, deltaY: -1, timestamp: 9)).encoded()
        #expect(encoded.count == (kind.isPencil ? 35 : 26))
        #expect(encoded[1] == kind.rawValue)
    }

    @Test func firstUnreservedInputKindThrows() {
        var encoded = ControlMessage.input(InputEvent(kind: .spaceSwipe, x: 0, y: 0, timestamp: 0)).encoded()
        encoded[1] = 17
        #expect(throws: ControlMessageError.unknownInputKind(17)) { try ControlMessage(decoding: encoded) }
    }

    @Test func nonPencilKindDecodesIdlePencil() throws {
        let decoded = try ControlMessage(decoding: ControlMessage.input(InputEvent(kind: .touchDown, x: 0, y: 0, timestamp: 1)).encoded())
        guard case let .input(event) = decoded else { Issue.record("not input"); return }
        #expect(event.pencil == .idle)
    }

    @Test func pencilStateFollowsTimestamp() {
        let state = PencilState(pressure: 0x0102, tiltX: -2, tiltY: 3, rotation: 0x0A0B, flags: [.leavesProximity])
        let encoded = ControlMessage.input(InputEvent(kind: .pencilMove, x: 0, y: 0, timestamp: 0, pencil: state)).encoded()
        #expect(Array(encoded.suffix(9)) == [0x01, 0x02, 0xFF, 0xFE, 0x00, 0x03, 0x0A, 0x0B, 0x02])
    }

    @Test func minimumTiltDecodesAsMinusOne() throws {
        var encoded = ControlMessage.input(InputEvent(kind: .pencilMove, x: 0, y: 0, timestamp: 0)).encoded()
        encoded[28] = 0x80
        encoded[29] = 0x00
        encoded[30] = 0x80
        encoded[31] = 0x00
        guard case let .input(event) = try ControlMessage(decoding: encoded) else { Issue.record("not input"); return }
        #expect(event.pencil.tiltX == -32767)
        #expect(event.pencil.tiltY == -32767)
        #expect(PencilConversion.tilt(event.pencil.tiltX) == -1)
    }

    @Test(arguments: [UInt8(0x04), 0x80, 0xFF])
    func unknownPencilFlagsThrow(_ flags: UInt8) {
        var encoded = ControlMessage.input(InputEvent(kind: .pencilUp, x: 0, y: 0, timestamp: 0)).encoded()
        encoded[encoded.count - 1] = flags
        #expect(throws: ControlMessageError.invalidPencilFlags(flags)) { try ControlMessage(decoding: encoded) }
    }

    @Test func unknownInputKindThrows() {
        var encoded = ControlMessage.input(InputEvent(kind: .touchUp, x: 0, y: 0, timestamp: 0)).encoded()
        encoded[1] = 0x77
        #expect(throws: ControlMessageError.unknownInputKind(0x77)) { try ControlMessage(decoding: encoded) }
    }

    @Test(arguments: ByeReason.allCases)
    func everyByeReasonRoundTrips(_ reason: ByeReason) throws {
        #expect(try ControlMessage(decoding: ControlMessage.bye(reason).encoded()) == .bye(reason))
    }

    @Test func unknownByeReasonThrows() {
        #expect(throws: ControlMessageError.unknownByeReason(0x42)) { try ControlMessage(decoding: Data([11, 0x42])) }
        #expect(throws: ControlMessageError.unknownByeReason(9)) { try ControlMessage(decoding: Data([11, 9])) }
    }

    @Test(arguments: CameraStatus.allCases)
    func everyCameraStatusRoundTrips(_ status: CameraStatus) throws {
        #expect(try ControlMessage(decoding: ControlMessage.cameraStatus(status).encoded()) == .cameraStatus(status))
    }

    @Test func unknownCameraStatusThrows() {
        #expect(throws: ControlMessageError.unknownCameraStatus(0x09)) { try ControlMessage(decoding: Data([18, 0x09])) }
    }

    @Test func cameraMessagesUseTypesSixteenToNineteen() {
        #expect(ControlMessage.cameraOn(videoPort: 0x0102).encoded() == Data([16, 1, 2]))
        #expect(ControlMessage.cameraOff.encoded() == Data([17]))
        #expect(ControlMessage.cameraStatus(.denied).encoded() == Data([18, 3]))
        #expect(ControlMessage.cameraKeyframeRequest.encoded() == Data([19]))
    }

    @Test func audioMessagesUseTypesTwentyToTwentyTwo() {
        #expect(ControlMessage.audioRequest(enabled: true).encoded() == Data([20, 1]))
        #expect(ControlMessage.audioStatus(enabled: true, port: 0x0102).encoded() == Data([21, 1, 1, 2]))
        #expect(ControlMessage.audioStatus(enabled: false, port: 0).encoded() == Data([21, 0, 0, 0]))
        #expect(ControlMessage.audioUnavailable.encoded() == Data([22]))
    }

    @Test func clipboardMessagesUseTypesTwentyThreeToTwentyFive() {
        #expect(ControlMessage.clipboardOffer(transferID: 0x0102_0304, kind: .png, totalLength: 0x0005_0607).encoded() == Data([23, 1, 2, 3, 4, 2, 0, 5, 6, 7]))
        #expect(ControlMessage.clipboardChunk(transferID: 1, offset: 0x0000_8000, data: Data([9, 8])).encoded() == Data([24, 0, 0, 0, 1, 0, 0, 0x80, 0, 0, 2, 9, 8]))
        #expect(ControlMessage.clipboardSync(enabled: true).encoded() == Data([25, 1]))
        #expect(ControlMessage.clipboardSync(enabled: false).encoded() == Data([25, 0]))
    }

    @Test func micMessagesUseTypesTwentyEightToThirty() {
        #expect(ControlMessage.micOn(port: 52_001).encoded() == Data([0x1C, 0xCB, 0x21]))
        #expect(ControlMessage.micOff(reason: .blackHoleMissing).encoded() == Data([0x1D, 0x01]))
        #expect(ControlMessage.micStatus(.on).encoded() == Data([0x1E, 0x02]))
    }

    @Test(arguments: MicStatus.allCases)
    func everyMicStatusRoundTrips(_ status: MicStatus) throws {
        #expect(try ControlMessage(decoding: ControlMessage.micStatus(status).encoded()) == .micStatus(status))
    }

    @Test(arguments: MicOffReason.allCases)
    func everyMicOffReasonRoundTrips(_ reason: MicOffReason) throws {
        #expect(try ControlMessage(decoding: ControlMessage.micOff(reason: reason).encoded()) == .micOff(reason: reason))
    }

    @Test func micStatusAndReasonValuesMatchProtocol() {
        #expect(MicStatus.allCases.map(\.rawValue) == [0, 1, 2, 3, 4])
        #expect(MicOffReason.allCases.map(\.rawValue) == [0, 1, 2])
    }

    @Test func unknownMicStatusThrows() {
        #expect(throws: ControlMessageError.unknownMicStatus(5)) { try ControlMessage(decoding: Data([0x1E, 5])) }
    }

    @Test func unknownMicOffReasonThrows() {
        #expect(throws: ControlMessageError.unknownMicOffReason(3)) { try ControlMessage(decoding: Data([0x1D, 3])) }
    }

    @Test func micMessagesRejectTrailingBytes() {
        #expect(throws: ControlMessageError.trailingBytes) { try ControlMessage(decoding: Data([0x1C, 0xCB, 0x21, 0x00])) }
        #expect(throws: ControlMessageError.trailingBytes) { try ControlMessage(decoding: Data([0x1D, 0x01, 0x00])) }
        #expect(throws: ControlMessageError.trailingBytes) { try ControlMessage(decoding: Data([0x1E, 0x02, 0x00])) }
    }

    @Test func displayMessagesUseTypesTwentySixAndTwentySeven() {
        let portrait = ClientDisplay(pixelWidth: 2048, pixelHeight: 2732, scale: 2)
        #expect(ControlMessage.displayChange(sequence: 0x0102, display: portrait).encoded() == Data([0x1A, 0x01, 0x02, 0x08, 0x00, 0x0A, 0xAC, 0x02, 0x00, 0x00, 0x00, 0x00]))
        #expect(ControlMessage.displayChanged(sequence: 0x0102, displayWidth: 2048, displayHeight: 2732, video: portrait.streamSize).encoded()
            == Data([0x1B, 0x01, 0x02, 0x08, 0x00, 0x0A, 0xAC, 0x08, 0x00, 0x0A, 0xAC]))
    }

    @Test func phoneScaleChangeBytesMatchProtocolExamples() {
        let phoneMoreSpace = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 2)
        let phoneDefault = ClientDisplay(pixelWidth: 2868, pixelHeight: 1320, scale: 3)
        #expect(ControlMessage.displayChange(sequence: 1, display: phoneMoreSpace).encoded() == Data([0x1A, 0x00, 0x01, 0x0B, 0x34, 0x05, 0x28, 0x02, 0x00, 0x00, 0x00, 0x00]))
        #expect(ControlMessage.displayChanged(sequence: 1, displayWidth: phoneMoreSpace.streamWidth, displayHeight: phoneMoreSpace.streamHeight, video: phoneMoreSpace.streamSize).encoded()
            == Data([0x1B, 0x00, 0x01, 0x0B, 0x34, 0x05, 0x28, 0x0B, 0x34, 0x05, 0x28]))
        #expect(ControlMessage.displayChange(sequence: 2, display: phoneDefault).encoded() == Data([0x1A, 0x00, 0x02, 0x0B, 0x34, 0x05, 0x28, 0x03, 0x00, 0x00, 0x00, 0x00]))
        #expect(ControlMessage.displayChanged(sequence: 2, displayWidth: phoneDefault.streamWidth, displayHeight: phoneDefault.streamHeight, video: phoneDefault.streamSize).encoded()
            == Data([0x1B, 0x00, 0x02, 0x07, 0x78, 0x03, 0x70, 0x07, 0x78, 0x03, 0x70]))
    }

    @Test func truncatedDisplayChangeThrowsTruncated() {
        let encoded = ControlMessage.displayChange(sequence: 1, display: ipadAir13).encoded()
        for length in 1..<encoded.count {
            #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: encoded.prefix(length)) }
        }
        let changed = ControlMessage.displayChanged(sequence: 1, displayWidth: 2732, displayHeight: 2048).encoded()
        for length in 1..<changed.count {
            #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: changed.prefix(length)) }
        }
    }

    @Test(arguments: [
        ClientDisplay(pixelWidth: 638, pixelHeight: 1640, scale: 2),
        ClientDisplay(pixelWidth: 2048, pixelHeight: 2731, scale: 1),
        ClientDisplay(pixelWidth: 2048, pixelHeight: 2732, scale: 0),
        ClientDisplay(pixelWidth: 2048, pixelHeight: 2732, scale: 3),
    ])
    func displayChangeWithInvalidDisplayThrows(_ display: ClientDisplay) {
        let encoded = ControlMessage.displayChange(sequence: 1, display: display).encoded()
        #expect(throws: ControlMessageError.invalidDisplay(width: display.pixelWidth, height: display.pixelHeight, scale: display.scale)) {
            try ControlMessage(decoding: encoded)
        }
    }

    @Test func fullClipboardChunkRoundTripsAndFitsInFrame() throws {
        let message = ControlMessage.clipboardChunk(transferID: 3, offset: 32_768, data: Data(repeating: 0xAB, count: ClipboardConstants.chunkByteCount))
        let encoded = message.encoded()
        #expect(encoded.count == 11 + ClipboardConstants.chunkByteCount)
        #expect(encoded.count + SessionCipher.overhead <= ControlConstants.maxFrameLength)
        #expect(try ControlMessage(decoding: encoded) == message)
    }

    @Test func unknownClipboardKindThrows() {
        #expect(throws: ControlMessageError.unknownClipboardKind(4)) { try ControlMessage(decoding: Data([23, 0, 0, 0, 1, 4, 0, 0, 0, 1])) }
    }

    @Test(arguments: [0, ControlConstants.maxSecretTextCharacters + 1])
    func invalidSecretTextLengthThrows(_ count: Int) {
        let encoded = ControlMessage.secretText(String(repeating: "x", count: count)).encoded()
        #expect(throws: ControlMessageError.invalidSecretTextLength(count)) { try ControlMessage(decoding: encoded) }
    }

    @Test func unknownSecretTextResultThrows() {
        #expect(throws: ControlMessageError.unknownSecretTextResult(9)) { try ControlMessage(decoding: Data([47, 9])) }
    }

    @Test(arguments: [
        (ClipboardKind.text, UInt32(0)),
        (ClipboardKind.text, UInt32(ClipboardConstants.maxTextByteCount + 1)),
        (ClipboardKind.png, UInt32(0)),
        (ClipboardKind.png, UInt32(ClipboardConstants.maxImageByteCount + 1)),
        (ClipboardKind.jpeg, UInt32(ClipboardConstants.maxImageByteCount + 1)),
    ])
    func invalidClipboardLengthThrows(_ kind: ClipboardKind, _ length: UInt32) {
        let encoded = ControlMessage.clipboardOffer(transferID: 1, kind: kind, totalLength: length).encoded()
        #expect(throws: ControlMessageError.invalidClipboardLength(kind: kind, length: length)) { try ControlMessage(decoding: encoded) }
    }

    @Test func clipboardOfferAcceptsTextLimit() throws {
        let message = ControlMessage.clipboardOffer(transferID: 1, kind: .text, totalLength: UInt32(ClipboardConstants.maxTextByteCount))
        #expect(try ControlMessage(decoding: message.encoded()) == message)
    }

    @Test(arguments: [0, ClipboardConstants.chunkByteCount + 1])
    func invalidClipboardChunkThrows(_ count: Int) {
        let encoded = ControlMessage.clipboardChunk(transferID: 1, offset: 0, data: Data(repeating: 1, count: count)).encoded()
        #expect(throws: ControlMessageError.invalidClipboardChunk(count)) { try ControlMessage(decoding: encoded) }
    }

    @Test func audioStatusWithInvalidBoolThrows() {
        #expect(throws: ControlMessageError.invalidBool(2)) { try ControlMessage(decoding: Data([21, 2, 0, 0])) }
    }

    @Test func byeWithoutReasonIsTruncated() {
        #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: Data([11])) }
    }

    @Test func invalidUTF8Throws() {
        let encoded = Data([2, 0, 2, 0xC3, 0x28, 0, 0])
        #expect(throws: ControlMessageError.invalidUTF8) { try ControlMessage(decoding: encoded) }
    }

    @Test func textIsTypeThirtyOneWithLengthPrefixedUTF8() {
        #expect(ControlMessage.text("ã").encoded() == Data([0x1F, 0x00, 0x02, 0xC3, 0xA3]))
    }

    @Test func emptyTextThrows() {
        #expect(throws: ControlMessageError.invalidTextLength(0)) { try ControlMessage(decoding: Data([0x1F, 0x00, 0x00])) }
    }

    @Test func textOverLimitThrows() {
        let encoded = ControlMessage.text(String(repeating: "x", count: ControlConstants.maxTextByteCount + 1)).encoded()
        #expect(throws: ControlMessageError.invalidTextLength(ControlConstants.maxTextByteCount + 1)) { try ControlMessage(decoding: encoded) }
    }

    @Test func textWithInvalidUTF8Throws() {
        #expect(throws: ControlMessageError.invalidUTF8) { try ControlMessage(decoding: Data([0x1F, 0x00, 0x02, 0xC3, 0x28])) }
    }

    @Test func textWithTrailingBytesThrows() {
        #expect(throws: ControlMessageError.trailingBytes) { try ControlMessage(decoding: ControlMessage.text("a").encoded() + Data([0])) }
    }

    @Test func typeAfterSecretTextResultIsUnknown() {
        #expect(throws: ControlMessageError.unknownType(48)) { try ControlMessage(decoding: Data([48])) }
    }

    @Test func secretMessagesUseTheirTypeNumbers() {
        #expect(ControlMessage.secretText("a").encoded() == Data([46, 0, 1, 0x61]))
        #expect(ControlMessage.secretTextResult(.noSecureField).encoded() == Data([47, 1]))
    }

    @Test func mediaMessagesUseTheirTypeNumbers() {
        #expect(ControlMessage.mediaUsage(.idle).encoded() == Data([44, 0, 0, 0, 0, 0, 0, 0]))
        #expect(ControlMessage.useMicAsMacDefault.encoded() == Data([45]))
    }

    @Test func tooManyMicAppsThrows() {
        let count = UInt8(ControlConstants.maxMediaAppCount + 1)
        #expect(throws: ControlMessageError.tooManyMediaApps(Int(count))) { try ControlMessage(decoding: Data([44, count])) }
    }

    @Test func tooManyOtherMicAppsThrows() {
        let count = UInt8(ControlConstants.maxMediaAppCount + 1)
        #expect(throws: ControlMessageError.tooManyMediaApps(Int(count))) { try ControlMessage(decoding: Data([44, 0, count])) }
    }

    @Test func mediaUsageBytesFollowTheDocumentedLayout() {
        let usage = MacMediaUsage(
            micApps: ["Zo"],
            otherMicApps: [],
            isBlackHoleDefaultInput: true,
            defaultInputName: "",
            outputApps: ["Sp"],
            otherOutputApps: [DeviceApp(app: "Zo", device: "Mac")]
        )
        #expect(ControlMessage.mediaUsage(usage).encoded() == Data([
            44,
            1, 0, 2, 0x5A, 0x6F,
            0,
            1,
            0, 0,
            1, 0, 2, 0x53, 0x70,
            1, 0, 2, 0x5A, 0x6F, 0, 3, 0x4D, 0x61, 0x63,
        ]))
    }

    @Test func tooManyOutputAppsThrows() {
        let count = UInt8(ControlConstants.maxMediaAppCount + 1)
        #expect(throws: ControlMessageError.tooManyMediaApps(Int(count))) { try ControlMessage(decoding: Data([44, 0, 0, 0, 0, 0, count])) }
    }

    @Test func tooManyOtherOutputAppsThrows() {
        let count = UInt8(ControlConstants.maxMediaAppCount + 1)
        #expect(throws: ControlMessageError.tooManyMediaApps(Int(count))) { try ControlMessage(decoding: Data([44, 0, 0, 0, 0, 0, 0, count])) }
    }

    @Test func outputDeviceNameOverLimitThrows() {
        let size = ControlConstants.maxMediaNameByteCount + 1
        var usage = MacMediaUsage.idle
        usage.otherOutputApps = [DeviceApp(app: "Zoom", device: String(repeating: "a", count: size))]
        #expect(throws: ControlMessageError.mediaNameTooLong(size)) { try ControlMessage(decoding: ControlMessage.mediaUsage(usage).encoded()) }
    }

    @Test func mediaUsageWithoutOutputListsIsTruncated() {
        #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: Data([44, 0, 0, 0, 0, 0])) }
    }

    @Test func mediaNameOverLimitThrows() {
        let size = ControlConstants.maxMediaNameByteCount + 1
        var usage = MacMediaUsage.idle
        usage.micApps = [String(repeating: "a", count: size)]
        #expect(throws: ControlMessageError.mediaNameTooLong(size)) { try ControlMessage(decoding: ControlMessage.mediaUsage(usage).encoded()) }
    }

    @Test func defaultInputNameOverLimitThrows() {
        let size = ControlConstants.maxMediaNameByteCount + 1
        var usage = MacMediaUsage.idle
        usage.defaultInputName = String(repeating: "a", count: size)
        #expect(throws: ControlMessageError.mediaNameTooLong(size)) { try ControlMessage(decoding: ControlMessage.mediaUsage(usage).encoded()) }
    }

    @Test func mediaUsageWithInvalidBoolThrows() {
        #expect(throws: ControlMessageError.invalidBool(2)) { try ControlMessage(decoding: Data([44, 0, 0, 2, 0, 0])) }
    }

    @Test func fullMediaUsageFitsInOneFrame() throws {
        let name = String(repeating: "🙂", count: ControlConstants.maxMediaNameByteCount / 4)
        let usage = MacMediaUsage(
            micApps: Array(repeating: name, count: ControlConstants.maxMediaAppCount),
            otherMicApps: Array(repeating: DeviceApp(app: name, device: name), count: ControlConstants.maxMediaAppCount),
            isBlackHoleDefaultInput: true,
            defaultInputName: name,
            outputApps: Array(repeating: name, count: ControlConstants.maxMediaAppCount),
            otherOutputApps: Array(repeating: DeviceApp(app: name, device: name), count: ControlConstants.maxMediaAppCount)
        )
        let encoded = ControlMessage.mediaUsage(usage).encoded()
        #expect(try ControlMessage(decoding: encoded) == .mediaUsage(usage))
        #expect(encoded.count + SessionCipher.overhead <= ControlConstants.maxFrameLength)
    }

    @Test func newMessagesUseTheirTypeNumbers() {
        #expect(ControlMessage.changeHostSetting(.quality(.smooth)).encoded() == Data([37, 2, 1]))
        #expect(ControlMessage.openMacSettings(.displays).encoded() == Data([38, 1]))
        #expect(ControlMessage.appUsageRequest.encoded() == Data([39]))
        #expect(ControlMessage.quitApp(pid: 0x0102_0304).encoded() == Data([41, 1, 2, 3, 4]))
        #expect(ControlMessage.forgetOtherDevices.encoded() == Data([42]))
    }

    @Test func unknownQualityModeThrows() {
        #expect(throws: ControlMessageError.unknownQualityMode(3)) { try ControlMessage(decoding: Data([37, 2, 3])) }
    }

    @Test func unknownHostSettingKindThrows() {
        #expect(throws: ControlMessageError.unknownHostSettingKind(9)) { try ControlMessage(decoding: Data([37, 9, 0])) }
    }

    @Test func unknownMacSettingsPaneThrows() {
        #expect(throws: ControlMessageError.unknownMacSettingsPane(2)) { try ControlMessage(decoding: Data([38, 2])) }
    }

    @Test func tooManyAppsThrows() {
        let count = UInt8(ControlConstants.maxAppUsageCount + 1)
        #expect(throws: ControlMessageError.tooManyApps(Int(count))) { try ControlMessage(decoding: Data([40, count])) }
    }

    @Test func appIconOverLimitThrows() {
        let size = ControlConstants.maxAppIconByteCount + 1
        let encoded = ControlMessage.appIcon(pid: 1, icon: Data(repeating: 0, count: size)).encoded()
        #expect(throws: ControlMessageError.appIconTooLarge(size)) { try ControlMessage(decoding: encoded) }
    }

    @Test func tooManyDeviceNamesThrows() {
        let count = UInt8(ControlConstants.maxOtherDeviceNames + 1)
        #expect(throws: ControlMessageError.tooManyDeviceNames(Int(count))) { try ControlMessage(decoding: Data([36, 0, 0, 0, 0, 0, count])) }
    }

    @Test func hostSettingsWithInvalidBoolThrows() {
        #expect(throws: ControlMessageError.invalidBool(2)) { try ControlMessage(decoding: Data([36, 2, 0, 0, 0, 0, 0])) }
    }

    @Test func fullAppUsageFitsInOneFrame() {
        let apps = (0..<ControlConstants.maxAppUsageCount).map {
            AppUsage(pid: Int32($0), name: String(repeating: "🙂", count: ControlConstants.maxAppNameByteCount / 4), cpuPercent: 100, memoryBytes: .max)
        }
        #expect(ControlMessage.appUsage(apps).encoded().count + SessionCipher.overhead <= ControlConstants.maxFrameLength)
    }

    @Test func invalidBoolThrows() {
        #expect(throws: ControlMessageError.invalidBool(2)) { try ControlMessage(decoding: Data([4, 2])) }
    }

    @Test func trailingBytesThrow() {
        #expect(throws: ControlMessageError.trailingBytes) { try ControlMessage(decoding: ControlMessage.bye(.closing).encoded() + Data([0])) }
    }

    @Test func integersAreBigEndian() {
        #expect(ControlMessage.ping(clientTime: 0x0102_0304_0506_0708).encoded() == Data([7, 1, 2, 3, 4, 5, 6, 7, 8]))
    }

    @Test func pairingTypeBytesFollowFlowOrder() {
        #expect(ControlMessage.pairReveal(clientPairNonce: Data()).encoded() == Data([3, 0, 0]))
        #expect(ControlMessage.pairConfirm(accepted: true).encoded() == Data([4, 1]))
        #expect(ControlMessage.bye(.closing).encoded() == Data([11, 0]))
        #expect(ControlMessage.bye(.displayUnavailable).encoded() == Data([11, 3]))
        #expect(ControlMessage.bye(.replaced).encoded() == Data([0x0B, 0x04]))
        #expect(ControlMessage.bye(.ended).encoded() == Data([0x0B, 0x08]))
    }

    @Test func lossReportIsTypeTwelveWithBigEndianCounts() {
        #expect(ControlMessage.lossReport(received: 0x0102_0304, lost: 0x0506_0708).encoded() == Data([12, 1, 2, 3, 4, 5, 6, 7, 8]))
    }

    @Test func helloCarriesDisplayAfterVideoPort() {
        let encoded = ControlMessage.hello(protocolVersion: 3, deviceID: UUID(), deviceName: "", clientNonce: Data(), videoPort: 0x0102, display: ipadAir13, isAutomatic: false, role: .screen).encoded()
        #expect(encoded.suffix(13) == Data([0x01, 0x02, 0x0A, 0xAC, 0x08, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]))
    }

    @Test(arguments: [false, true])
    func helloCarriesAutomaticFlagAfterDisplay(_ isAutomatic: Bool) throws {
        let message = ControlMessage.hello(protocolVersion: 17, deviceID: UUID(), deviceName: "iPhone", clientNonce: Data(), videoPort: 9, display: ipadAir13, isAutomatic: isAutomatic, role: .screen)
        let encoded = message.encoded()
        #expect(encoded[encoded.count - 6] == (isAutomatic ? 1 : 0))
        #expect(try ControlMessage(decoding: encoded) == message)
    }

    @Test func helloWithInvalidAutomaticFlagThrows() {
        var encoded = ControlMessage.hello(protocolVersion: 17, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9, display: ipadAir13, isAutomatic: true, role: .screen).encoded()
        encoded[encoded.count - 6] = 2
        #expect(throws: ControlMessageError.invalidBool(2)) { try ControlMessage(decoding: encoded) }
    }

    @Test func helloWithoutAutomaticFlagIsTruncated() {
        let encoded = ControlMessage.hello(protocolVersion: 17, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9, display: ipadAir13, isAutomatic: false, role: .screen).encoded()
        #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: encoded.dropLast(6)) }
    }

    @Test(arguments: SessionRole.allCases)
    func helloCarriesRoleBeforeVideoSize(_ role: SessionRole) throws {
        let message = ControlMessage.hello(protocolVersion: 18, deviceID: UUID(), deviceName: "iPhone", clientNonce: Data(), videoPort: 0, display: ipadAir13, isAutomatic: true, role: role)
        let encoded = message.encoded()
        #expect(encoded[encoded.count - 5] == role.rawValue)
        #expect(try ControlMessage(decoding: encoded) == message)
    }

    @Test func helloWithUnknownRoleThrows() {
        var encoded = ControlMessage.hello(protocolVersion: 18, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9, display: ipadAir13, isAutomatic: false, role: .screen).encoded()
        encoded[encoded.count - 5] = 9
        #expect(throws: ControlMessageError.unknownSessionRole(9)) { try ControlMessage(decoding: encoded) }
    }

    @Test func useAsTrackpadByeCarriesDeviceName() throws {
        let encoded = ControlMessage.bye(.useAsTrackpad, deviceName: "iPad").encoded()
        #expect(encoded == Data([0x0B, 0x06, 0x00, 0x04]) + Data("iPad".utf8))
        #expect(try ControlMessage(decoding: encoded) == .bye(.useAsTrackpad, deviceName: "iPad"))
    }

    @Test func trackpadMessagesUseTypes32And33() throws {
        #expect(ControlMessage.trackpadRequest(enabled: true).encoded() == Data([32, 1]))
        #expect(ControlMessage.trackpadStatus(connected: false).encoded() == Data([33, 0]))
        #expect(try ControlMessage(decoding: Data([32, 0])) == .trackpadRequest(enabled: false))
        #expect(try ControlMessage(decoding: Data([33, 1])) == .trackpadStatus(connected: true))
        #expect(ControlMessage.hostAppearance(isDark: true).encoded() == Data([34, 1]))
        #expect(try ControlMessage(decoding: Data([34, 0])) == .hostAppearance(isDark: false))
    }

    @Test func busyByeCarriesDeviceName() throws {
        let encoded = ControlMessage.bye(.busy, deviceName: "iPad").encoded()
        #expect(encoded == Data([0x0B, 0x05, 0x00, 0x04]) + Data("iPad".utf8))
        #expect(try ControlMessage(decoding: encoded) == .bye(.busy, deviceName: "iPad"))
    }

    @Test func busyByeWithoutDeviceNameIsTruncated() {
        #expect(throws: ControlMessageError.truncated) { try ControlMessage(decoding: Data([0x0B, 0x05])) }
    }

    @Test func otherByeReasonsDropDeviceName() {
        #expect(ControlMessage.bye(.replaced, deviceName: "iPad").encoded() == Data([0x0B, 0x04]))
    }

    @Test(arguments: [
        ClientDisplay(pixelWidth: 638, pixelHeight: 1640, scale: 2),
        ClientDisplay(pixelWidth: 8194, pixelHeight: 1640, scale: 2),
        ClientDisplay(pixelWidth: 2360, pixelHeight: 0, scale: 2),
        ClientDisplay(pixelWidth: 2360, pixelHeight: .max, scale: 2),
        ClientDisplay(pixelWidth: 2361, pixelHeight: 1640, scale: 1),
        ClientDisplay(pixelWidth: 2360, pixelHeight: 1641, scale: 1),
        ClientDisplay(pixelWidth: 2360, pixelHeight: 1640, scale: 0),
        ClientDisplay(pixelWidth: 2360, pixelHeight: 1640, scale: 4),
        ClientDisplay(pixelWidth: 2732, pixelHeight: 2048, scale: 3),
    ])
    func helloWithInvalidDisplayThrows(_ display: ClientDisplay) {
        let encoded = ControlMessage.hello(protocolVersion: 3, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9, display: display, isAutomatic: false, role: .screen).encoded()
        #expect(throws: ControlMessageError.invalidDisplay(width: display.pixelWidth, height: display.pixelHeight, scale: display.scale)) {
            try ControlMessage(decoding: encoded)
        }
    }

    @Test(arguments: [
        ClientDisplay(pixelWidth: 640, pixelHeight: 640, scale: 1),
        ClientDisplay(pixelWidth: 8192, pixelHeight: 8192, scale: 2),
        ClientDisplay(pixelWidth: 2208, pixelHeight: 1242, scale: 3),
    ])
    func helloAcceptsDisplayLimits(_ display: ClientDisplay) throws {
        let message = ControlMessage.hello(protocolVersion: 3, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(), videoPort: 9, display: display, isAutomatic: false, role: .screen)
        #expect(try ControlMessage(decoding: message.encoded()) == message)
    }

    @Test func decodesFromSlicedData() throws {
        let encoded = Data([0xAA]) + ControlMessage.pong(clientTime: 5, hostTime: 6).encoded()
        #expect(try ControlMessage(decoding: encoded.dropFirst()) == .pong(clientTime: 5, hostTime: 6))
    }
}

@Suite struct ControlFramingTests {
    @Test func frameHasBigEndianLengthPrefix() {
        #expect(ControlFraming.frame(Data([9, 8, 7])) == Data([0, 0, 0, 3, 9, 8, 7]))
    }

    @Test func deframesSplitFrameByteByByte() throws {
        let payload = ControlMessage.hello(protocolVersion: 3, deviceID: UUID(), deviceName: "iPad", clientNonce: Data(count: 32), videoPort: 9, display: ipadAir13, isAutomatic: false, role: .screen).encoded()
        let framed = ControlFraming.frame(payload)
        var deframer = ControlDeframer()
        var received: [Data] = []
        for byte in framed {
            received += try deframer.append(Data([byte]))
        }
        #expect(received == [payload])
    }

    @Test func deframesMultipleFramesInOneChunk() throws {
        let payloads = [Data([1]), Data(), Data(repeating: 5, count: 300)]
        let chunk = payloads.map(ControlFraming.frame).reduce(Data(), +)
        var deframer = ControlDeframer()
        #expect(try deframer.append(chunk) == payloads)
    }

    @Test func deframesFrameSpanningChunks() throws {
        let first = ControlFraming.frame(Data([1, 2, 3]))
        let second = ControlFraming.frame(Data([4, 5]))
        let stream = first + second
        var deframer = ControlDeframer()
        #expect(try deframer.append(stream.prefix(5)) == [])
        #expect(try deframer.append(stream.dropFirst(5).prefix(4)) == [Data([1, 2, 3])])
        #expect(try deframer.append(stream.dropFirst(9)) == [Data([4, 5])])
    }

    @Test func acceptsMaximumFrame() throws {
        let payload = Data(repeating: 1, count: ControlConstants.maxFrameLength)
        var deframer = ControlDeframer()
        #expect(try deframer.append(ControlFraming.frame(payload)) == [payload])
    }

    @Test func rejectsOversizedFrame() {
        var deframer = ControlDeframer()
        let header = Data([0, 1, 0, 1])
        #expect(throws: ControlMessageError.frameTooLarge(65_537)) { try deframer.append(header) }
    }
}
