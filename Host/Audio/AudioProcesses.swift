import CoreAudio
import Foundation

enum AudioProcesses {
    static func recordingInput() -> [AudioInputProcess] {
        AudioDevices.objectIDs(kAudioHardwarePropertyProcessObjectList, of: AudioObjectID(kAudioObjectSystemObject)).compactMap { process in
            guard AudioDevices.globalUInt32(kAudioProcessPropertyIsRunningInput, of: process) == 1,
                  let pid = AudioDevices.globalUInt32(kAudioProcessPropertyPID, of: process)
            else { return nil }
            let devices = AudioDevices.objectIDs(kAudioProcessPropertyDevices, scope: kAudioObjectPropertyScopeInput, of: process)
            guard !devices.isEmpty else { return nil }
            return AudioInputProcess(
                pid: Int32(bitPattern: pid),
                bundleID: AudioDevices.string(kAudioProcessPropertyBundleID, of: process) ?? "",
                inputDevices: devices
            )
        }
    }
}
