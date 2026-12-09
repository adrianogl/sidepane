import AppKit
import CoreAudio
import SidePaneKit

final class MediaUsageMonitor: @unchecked Sendable {
    private typealias ResponsiblePID = @convention(c) (pid_t) -> pid_t

    private let queue = DispatchQueue(label: SystemConstants.mediaUsageQueueLabel, qos: .utility)
    private let responsiblePID: ResponsiblePID? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), SystemConstants.responsiblePIDSymbol)
        .map { unsafeBitCast($0, to: ResponsiblePID.self) }

    func sample(completion: @escaping (MacMediaUsage) -> Void) {
        queue.async { [self] in
            completion(currentUsage())
        }
    }

    func useBlackHoleAsDefaultInput(completion: @escaping (MacMediaUsage) -> Void) {
        queue.async { [self] in
            if let blackHole = AudioDevices.device(withUID: MicConstants.blackHoleUID) {
                let changed = AudioDevices.setDefaultInputDevice(blackHole)
                NSLog("SidePane: default input set to BlackHole ok=%d", changed ? 1 : 0)
            }
            completion(currentUsage())
        }
    }

    private func currentUsage() -> MacMediaUsage {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let regularApps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0.processIdentifier != ownPID }
        var deviceNames: [AudioObjectID: String] = [:]
        let deviceName = { (device: AudioObjectID) -> String in
            let name = deviceNames[device] ?? AudioDevices.name(of: device) ?? ""
            deviceNames[device] = name
            return name
        }
        var recordings: [MicRecording] = []
        for process in AudioProcesses.recordingInput() where process.pid != ownPID {
            guard let app = appName(for: process, regularApps: regularApps) else { continue }
            for device in process.devices {
                recordings.append(MicRecording(app: app, device: deviceName(device), isBlackHole: AudioDevices.uid(of: device) == MicConstants.blackHoleUID))
            }
        }
        let defaultOutput = AudioDevices.defaultOutputDevice()
        var playbacks: [OutputPlayback] = []
        for process in AudioProcesses.playingOutput() where process.pid != ownPID {
            guard let app = appName(for: process, regularApps: regularApps) else { continue }
            for device in process.devices {
                playbacks.append(OutputPlayback(app: app, device: deviceName(device), isSilencedOutput: Self.isSilencedOutput(device, defaultOutput: defaultOutput)))
            }
        }
        let defaultInput = AudioDevices.defaultInputDevice()
        return MacMediaUsage(
            recordings: recordings,
            playbacks: playbacks,
            isBlackHoleDefaultInput: defaultInput.flatMap(AudioDevices.uid(of:)) == MicConstants.blackHoleUID,
            defaultInputName: defaultInput.flatMap(AudioDevices.name(of:)) ?? ""
        )
    }

    private func appName(for process: AudioProcess, regularApps: [NSRunningApplication]) -> String? {
        if let app = regularApps.first(where: { $0.processIdentifier == process.pid }) {
            return displayName(of: app)
        }
        if let responsible = responsiblePID?(process.pid), responsible > 0,
           let app = regularApps.first(where: { $0.processIdentifier == responsible }) {
            return displayName(of: app)
        }
        let bundleIDs = regularApps.compactMap(\.bundleIdentifier)
        guard let owner = MediaAppOwner.bundleID(forHelper: process.bundleID, appBundleIDs: bundleIDs),
              let app = regularApps.first(where: { $0.bundleIdentifier == owner })
        else { return nil }
        return displayName(of: app)
    }

    private func displayName(of app: NSRunningApplication) -> String {
        (app.localizedName ?? app.bundleIdentifier ?? "\(app.processIdentifier)").trimmingCharacters(in: .controlCharacters)
    }

    private static func isSilencedOutput(_ device: AudioObjectID, defaultOutput: AudioObjectID?) -> Bool {
        if device == defaultOutput { return true }
        switch AudioDevices.globalUInt32(kAudioDevicePropertyTransportType, of: device) {
        case kAudioDeviceTransportTypeVirtual:
            return true
        case kAudioDeviceTransportTypeAggregate:
            return AudioDevices.objectIDs(kAudioAggregateDevicePropertyActiveSubDeviceList, of: device)
                .filter { !AudioDevices.objectIDs(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput, of: $0).isEmpty }
                .contains { $0 == defaultOutput || AudioDevices.globalUInt32(kAudioDevicePropertyTransportType, of: $0) == kAudioDeviceTransportTypeVirtual }
        default:
            return false
        }
    }
}
