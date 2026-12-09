import Testing
@testable import SidePaneKit

@Suite struct MediaUsageTests {
    @Test func recordingsSplitBlackHoleFromOtherMics() {
        let usage = MacMediaUsage(
            recordings: [
                MicRecording(app: "Zoom", device: "BlackHole 2ch", isBlackHole: true),
                MicRecording(app: "Google Chrome", device: "Microfone do MacBook Pro", isBlackHole: false),
            ],
            isBlackHoleDefaultInput: false,
            defaultInputName: "Microfone do MacBook Pro"
        )
        #expect(usage.micApps == ["Zoom"])
        #expect(usage.otherMicApps == [OtherMicApp(app: "Google Chrome", device: "Microfone do MacBook Pro")])
        #expect(usage.defaultInputName == "Microfone do MacBook Pro")
    }

    @Test func recordingsDropDuplicatesAndKeepOrder() {
        let usage = MacMediaUsage(
            recordings: [
                MicRecording(app: "Zoom", device: "BlackHole 2ch", isBlackHole: true),
                MicRecording(app: "Teams", device: "BlackHole 2ch", isBlackHole: true),
                MicRecording(app: "Zoom", device: "BlackHole 2ch", isBlackHole: true),
                MicRecording(app: "FaceTime", device: "AirPods", isBlackHole: false),
                MicRecording(app: "FaceTime", device: "AirPods", isBlackHole: false),
            ],
            isBlackHoleDefaultInput: true,
            defaultInputName: "BlackHole 2ch"
        )
        #expect(usage.micApps == ["Zoom", "Teams"])
        #expect(usage.otherMicApps == [OtherMicApp(app: "FaceTime", device: "AirPods")])
    }

    @Test func appOnBlackHoleIsNotWarnedAboutOtherMic() {
        let usage = MacMediaUsage(
            recordings: [
                MicRecording(app: "Google Chrome", device: "Microfone do MacBook Pro", isBlackHole: false),
                MicRecording(app: "Google Chrome", device: "BlackHole 2ch", isBlackHole: true),
            ],
            isBlackHoleDefaultInput: true,
            defaultInputName: "BlackHole 2ch"
        )
        #expect(usage.micApps == ["Google Chrome"])
        #expect(usage.otherMicApps.isEmpty)
    }

    @Test func recordingsAreCappedAndTruncated() {
        let longName = String(repeating: "ç", count: ControlConstants.maxMediaNameByteCount)
        let recordings = (0..<ControlConstants.maxMediaAppCount + 4).map {
            MicRecording(app: "App \($0)", device: longName, isBlackHole: $0.isMultiple(of: 2))
        }
        let usage = MacMediaUsage(recordings: recordings, isBlackHoleDefaultInput: false, defaultInputName: longName)
        #expect(usage.micApps.count == (ControlConstants.maxMediaAppCount + 4) / 2)
        #expect(usage.otherMicApps.allSatisfy { $0.device.utf8.count <= ControlConstants.maxMediaNameByteCount })
        #expect(usage.defaultInputName.utf8.count == ControlConstants.maxMediaNameByteCount)
        let many = (0..<40).map { MicRecording(app: "App \($0)", device: "BlackHole 2ch", isBlackHole: true) }
        #expect(MacMediaUsage(recordings: many, isBlackHoleDefaultInput: true, defaultInputName: "").micApps.count == ControlConstants.maxMediaAppCount)
    }

    @Test func truncationKeepsWholeScalars() {
        #expect(UTF8Truncation.truncated("ação", maxBytes: 2) == "a")
        #expect(UTF8Truncation.truncated("ação", maxBytes: 3) == "aç")
        #expect(UTF8Truncation.truncated("Zoom", maxBytes: 128) == "Zoom")
    }

    @Test func otherMicsAreGroupedByDevice() {
        let usage = MacMediaUsage(
            micApps: [],
            otherMicApps: [
                OtherMicApp(app: "Zoom", device: "Microfone do MacBook Pro"),
                OtherMicApp(app: "FaceTime", device: "AirPods"),
                OtherMicApp(app: "Chrome", device: "Microfone do MacBook Pro"),
                OtherMicApp(app: "Zoom", device: "AirPods"),
            ],
            isBlackHoleDefaultInput: false,
            defaultInputName: ""
        )
        #expect(usage.otherMicGroups == [
            OtherMicGroup(device: "Microfone do MacBook Pro", apps: ["Zoom", "Chrome"]),
            OtherMicGroup(device: "AirPods", apps: ["FaceTime", "Zoom"]),
        ])
        #expect(usage.otherMicAppNames == ["Zoom", "FaceTime", "Chrome"])
    }

    @Test func namesJoinWithCommaAndConjunction() {
        #expect(NameList.joined([], conjunction: "e") == "")
        #expect(NameList.joined(["pelo Zoom"], conjunction: "e") == "pelo Zoom")
        #expect(NameList.joined(["pelo Zoom", "pelo Chrome"], conjunction: "e") == "pelo Zoom e pelo Chrome")
        #expect(NameList.joined(["pelo Zoom", "pelo Chrome", "pelo Teams"], conjunction: "e") == "pelo Zoom, pelo Chrome e pelo Teams")
    }

    @Test func helperBelongsToTheLongestMatchingApp() {
        let apps = ["com.google.Chrome", "com.google", "com.microsoft.teams2", ""]
        #expect(MediaAppOwner.bundleID(forHelper: "com.google.Chrome.helper", appBundleIDs: apps) == "com.google.Chrome")
        #expect(MediaAppOwner.bundleID(forHelper: "com.microsoft.teams2.helper.renderer", appBundleIDs: apps) == "com.microsoft.teams2")
        #expect(MediaAppOwner.bundleID(forHelper: "com.google.ChromeX", appBundleIDs: ["com.google.Chrome"]) == nil)
        #expect(MediaAppOwner.bundleID(forHelper: "com.apple.WebKit.GPU", appBundleIDs: apps) == nil)
    }

    @Test func savedMicInputFallsBackToBuiltIn() {
        let available = ["built-in", "airpods"]
        #expect(MicInputChoice.preferredUID(saved: nil, available: available, builtIn: "built-in") == "built-in")
        #expect(MicInputChoice.preferredUID(saved: "airpods", available: available, builtIn: "built-in") == "airpods")
        #expect(MicInputChoice.preferredUID(saved: "usb", available: available, builtIn: "built-in") == "built-in")
        #expect(MicInputChoice.preferredUID(saved: "usb", available: ["airpods"], builtIn: nil) == nil)
    }
}
