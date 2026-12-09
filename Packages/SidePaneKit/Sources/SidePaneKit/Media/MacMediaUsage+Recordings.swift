extension MacMediaUsage {
    public init(recordings: [MicRecording], playbacks: [OutputPlayback], isBlackHoleDefaultInput: Bool, defaultInputName: String) {
        let limit = ControlConstants.maxMediaNameByteCount
        var micApps: [String] = []
        for recording in recordings where recording.isBlackHole {
            Self.appendUnique(UTF8Truncation.truncated(recording.app, maxBytes: limit), to: &micApps)
        }
        var otherMicApps: [DeviceApp] = []
        for recording in recordings where !recording.isBlackHole {
            let entry = Self.entry(app: recording.app, device: recording.device)
            guard !micApps.contains(entry.app) else { continue }
            Self.appendUnique(entry, to: &otherMicApps)
        }
        var outputApps: [String] = []
        var otherOutputApps: [DeviceApp] = []
        for playback in playbacks {
            if playback.isSilencedOutput {
                Self.appendUnique(UTF8Truncation.truncated(playback.app, maxBytes: limit), to: &outputApps)
            } else {
                Self.appendUnique(Self.entry(app: playback.app, device: playback.device), to: &otherOutputApps)
            }
        }
        self.init(
            micApps: Array(micApps.prefix(ControlConstants.maxMediaAppCount)),
            otherMicApps: Array(otherMicApps.prefix(ControlConstants.maxMediaAppCount)),
            isBlackHoleDefaultInput: isBlackHoleDefaultInput,
            defaultInputName: UTF8Truncation.truncated(defaultInputName, maxBytes: limit),
            outputApps: Array(outputApps.prefix(ControlConstants.maxMediaAppCount)),
            otherOutputApps: Array(otherOutputApps.prefix(ControlConstants.maxMediaAppCount))
        )
    }

    public var otherMicGroups: [DeviceAppGroup] {
        Self.groups(otherMicApps)
    }

    public var otherOutputGroups: [DeviceAppGroup] {
        Self.groups(otherOutputApps)
    }

    public var playingApps: [String] {
        (outputApps + otherOutputApps.map(\.app)).reduce(into: []) { names, app in
            Self.appendUnique(app, to: &names)
        }
    }

    private static func entry(app: String, device: String) -> DeviceApp {
        let limit = ControlConstants.maxMediaNameByteCount
        return DeviceApp(app: UTF8Truncation.truncated(app, maxBytes: limit), device: UTF8Truncation.truncated(device, maxBytes: limit))
    }

    private static func appendUnique<Element: Equatable>(_ element: Element, to list: inout [Element]) {
        if !list.contains(element) {
            list.append(element)
        }
    }

    private static func groups(_ entries: [DeviceApp]) -> [DeviceAppGroup] {
        var groups: [DeviceAppGroup] = []
        for entry in entries {
            if let index = groups.firstIndex(where: { $0.device == entry.device }) {
                groups[index].apps.append(entry.app)
            } else {
                groups.append(DeviceAppGroup(device: entry.device, apps: [entry.app]))
            }
        }
        return groups
    }
}
