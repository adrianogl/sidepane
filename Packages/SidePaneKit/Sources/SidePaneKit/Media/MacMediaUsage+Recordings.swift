extension MacMediaUsage {
    public init(recordings: [MicRecording], isBlackHoleDefaultInput: Bool, defaultInputName: String) {
        let limit = ControlConstants.maxMediaNameByteCount
        var micApps: [String] = []
        for recording in recordings where recording.isBlackHole {
            let app = UTF8Truncation.truncated(recording.app, maxBytes: limit)
            guard !micApps.contains(app) else { continue }
            micApps.append(app)
        }
        var otherMicApps: [OtherMicApp] = []
        for recording in recordings where !recording.isBlackHole {
            let entry = OtherMicApp(app: UTF8Truncation.truncated(recording.app, maxBytes: limit), device: UTF8Truncation.truncated(recording.device, maxBytes: limit))
            guard !micApps.contains(entry.app), !otherMicApps.contains(entry) else { continue }
            otherMicApps.append(entry)
        }
        self.init(
            micApps: Array(micApps.prefix(ControlConstants.maxMediaAppCount)),
            otherMicApps: Array(otherMicApps.prefix(ControlConstants.maxMediaAppCount)),
            isBlackHoleDefaultInput: isBlackHoleDefaultInput,
            defaultInputName: UTF8Truncation.truncated(defaultInputName, maxBytes: limit)
        )
    }

    public var otherMicGroups: [OtherMicGroup] {
        var groups: [OtherMicGroup] = []
        for entry in otherMicApps {
            if let index = groups.firstIndex(where: { $0.device == entry.device }) {
                groups[index].apps.append(entry.app)
            } else {
                groups.append(OtherMicGroup(device: entry.device, apps: [entry.app]))
            }
        }
        return groups
    }

    public var otherMicAppNames: [String] {
        otherMicApps.reduce(into: []) { names, entry in
            if !names.contains(entry.app) {
                names.append(entry.app)
            }
        }
    }
}
