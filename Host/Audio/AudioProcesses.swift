import CoreAudio
import Foundation

enum AudioProcesses {
    static func recordingInput() -> [AudioProcess] {
        running(kAudioProcessPropertyIsRunningInput, scope: kAudioObjectPropertyScopeInput)
    }

    static func playingOutput() -> [AudioProcess] {
        running(kAudioProcessPropertyIsRunningOutput, scope: kAudioObjectPropertyScopeOutput)
    }

    private static func running(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope) -> [AudioProcess] {
        AudioDevices.objectIDs(kAudioHardwarePropertyProcessObjectList, of: AudioObjectID(kAudioObjectSystemObject)).compactMap { process in
            guard AudioDevices.globalUInt32(selector, of: process) == 1,
                  let pid = AudioDevices.globalUInt32(kAudioProcessPropertyPID, of: process)
            else { return nil }
            let devices = AudioDevices.objectIDs(kAudioProcessPropertyDevices, scope: scope, of: process)
            guard !devices.isEmpty else { return nil }
            return AudioProcess(
                pid: Int32(bitPattern: pid),
                bundleID: AudioDevices.string(kAudioProcessPropertyBundleID, of: process) ?? "",
                devices: devices
            )
        }
    }
}
