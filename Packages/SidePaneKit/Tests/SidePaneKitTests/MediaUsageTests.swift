import Testing
@testable import SidePaneKit

@Suite struct MediaUsageTests {
    @Test func recordingsSplitBlackHoleFromOtherMics() {
        let usage = MacMediaUsage(
            recordings: [
                MicRecording(app: "Zoom", device: "BlackHole 2ch", isBlackHole: true),
                MicRecording(app: "Google Chrome", device: "Microfone do MacBook Pro", isBlackHole: false),
            ],
            playbacks: [],
            isBlackHoleDefaultInput: false,
            defaultInputName: "Microfone do MacBook Pro"
        )
        #expect(usage.micApps == ["Zoom"])
        #expect(usage.otherMicApps == [DeviceApp(app: "Google Chrome", device: "Microfone do MacBook Pro")])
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
            playbacks: [],
            isBlackHoleDefaultInput: true,
            defaultInputName: "BlackHole 2ch"
        )
        #expect(usage.micApps == ["Zoom", "Teams"])
        #expect(usage.otherMicApps == [DeviceApp(app: "FaceTime", device: "AirPods")])
    }

    @Test func appOnBlackHoleIsNotWarnedAboutOtherMic() {
        let usage = MacMediaUsage(
            recordings: [
                MicRecording(app: "Google Chrome", device: "Microfone do MacBook Pro", isBlackHole: false),
                MicRecording(app: "Google Chrome", device: "BlackHole 2ch", isBlackHole: true),
            ],
            playbacks: [],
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
        let usage = MacMediaUsage(recordings: recordings, playbacks: [], isBlackHoleDefaultInput: false, defaultInputName: longName)
        #expect(usage.micApps.count == (ControlConstants.maxMediaAppCount + 4) / 2)
        #expect(usage.otherMicApps.allSatisfy { $0.device.utf8.count <= ControlConstants.maxMediaNameByteCount })
        #expect(usage.defaultInputName.utf8.count == ControlConstants.maxMediaNameByteCount)
        let many = (0..<40).map { MicRecording(app: "App \($0)", device: "BlackHole 2ch", isBlackHole: true) }
        #expect(MacMediaUsage(recordings: many, playbacks: [], isBlackHoleDefaultInput: true, defaultInputName: "").micApps.count == ControlConstants.maxMediaAppCount)
    }

    @Test func playbacksSplitSilencedOutputFromOtherDevices() {
        let usage = MacMediaUsage(
            recordings: [],
            playbacks: [
                OutputPlayback(app: "Spotify", device: "Alto-falantes do MacBook Pro", isSilencedOutput: true),
                OutputPlayback(app: "Zoom", device: "Fone USB", isSilencedOutput: false),
                OutputPlayback(app: "Spotify", device: "Alto-falantes do MacBook Pro", isSilencedOutput: true),
                OutputPlayback(app: "Zoom", device: "Fone USB", isSilencedOutput: false),
                OutputPlayback(app: "Safari", device: "BlackHole 2ch", isSilencedOutput: true),
            ],
            isBlackHoleDefaultInput: false,
            defaultInputName: ""
        )
        #expect(usage.outputApps == ["Spotify", "Safari"])
        #expect(usage.otherOutputApps == [DeviceApp(app: "Zoom", device: "Fone USB")])
        #expect(usage.playingApps == ["Spotify", "Safari", "Zoom"])
    }

    @Test func appOnSilencedAndOtherOutputIsInBothLists() {
        let usage = MacMediaUsage(
            recordings: [],
            playbacks: [
                OutputPlayback(app: "Zoom", device: "Alto-falantes do MacBook Pro", isSilencedOutput: true),
                OutputPlayback(app: "Zoom", device: "Fone USB", isSilencedOutput: false),
            ],
            isBlackHoleDefaultInput: false,
            defaultInputName: ""
        )
        #expect(usage.outputApps == ["Zoom"])
        #expect(usage.otherOutputApps == [DeviceApp(app: "Zoom", device: "Fone USB")])
        #expect(usage.playingApps == ["Zoom"])
    }

    @Test func playbacksAreCappedAndTruncated() {
        let longName = String(repeating: "ç", count: ControlConstants.maxMediaNameByteCount)
        let playbacks = (0..<40).map {
            OutputPlayback(app: "\($0) \(longName)", device: longName, isSilencedOutput: $0.isMultiple(of: 2))
        }
        let usage = MacMediaUsage(recordings: [], playbacks: playbacks, isBlackHoleDefaultInput: false, defaultInputName: "")
        #expect(usage.outputApps.count == ControlConstants.maxMediaAppCount)
        #expect(usage.otherOutputApps.count == ControlConstants.maxMediaAppCount)
        #expect(usage.outputApps.allSatisfy { $0.utf8.count <= ControlConstants.maxMediaNameByteCount })
        #expect(usage.otherOutputApps.allSatisfy { $0.app.utf8.count <= ControlConstants.maxMediaNameByteCount && $0.device.utf8.count <= ControlConstants.maxMediaNameByteCount })
    }

    @Test func otherOutputsAreGroupedByDevice() {
        var usage = MacMediaUsage.idle
        usage.otherOutputApps = [
            DeviceApp(app: "Zoom", device: "Alto-falantes do MacBook Pro"),
            DeviceApp(app: "Teams", device: "Fone USB"),
            DeviceApp(app: "Chrome", device: "Alto-falantes do MacBook Pro"),
        ]
        #expect(usage.otherOutputGroups == [
            DeviceAppGroup(device: "Alto-falantes do MacBook Pro", apps: ["Zoom", "Chrome"]),
            DeviceAppGroup(device: "Fone USB", apps: ["Teams"]),
        ])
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
                DeviceApp(app: "Zoom", device: "Microfone do MacBook Pro"),
                DeviceApp(app: "FaceTime", device: "AirPods"),
                DeviceApp(app: "Chrome", device: "Microfone do MacBook Pro"),
                DeviceApp(app: "Zoom", device: "AirPods"),
            ],
            isBlackHoleDefaultInput: false,
            defaultInputName: "",
            outputApps: [],
            otherOutputApps: []
        )
        #expect(usage.otherMicGroups == [
            DeviceAppGroup(device: "Microfone do MacBook Pro", apps: ["Zoom", "Chrome"]),
            DeviceAppGroup(device: "AirPods", apps: ["FaceTime", "Zoom"]),
        ])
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
