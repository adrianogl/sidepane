import CoreAudio
import Foundation

final class OutputSilencer {
    var onDefaultOutputChange: ((OutputSilenceResult) -> Void)?
    private let defaults: UserDefaults
    private var defaultOutputListener: AudioObjectPropertyListenerBlock?
    private var isActive = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func silence() -> OutputSilenceResult {
        isActive = true
        watchDefaultOutput()
        return silenceDefaultOutput()
    }

    func restore() {
        isActive = false
        stopWatchingDefaultOutput()
        restoreSaved()
    }

    private func silenceDefaultOutput() -> OutputSilenceResult {
        restoreSaved()
        guard let device = AudioDevices.defaultOutputDevice(), let uid = AudioDevices.uid(of: device) else {
            NSLog("SidePane: no default audio output to silence")
            return .unsupported
        }
        guard uid != MicConstants.blackHoleUID else {
            NSLog("SidePane: default audio output is BlackHole, leaving it untouched")
            return .unsupported
        }
        let muteAddress = Self.outputAddress(kAudioDevicePropertyMute, element: kAudioObjectPropertyElementMain)
        if Self.isSettable(device, muteAddress), let previousMute = Self.read(device, muteAddress, initial: UInt32(0)) {
            save(SilencedOutput(deviceUID: uid, previousMute: previousMute, previousVolumes: []))
            if Self.write(device, muteAddress, AudioConstants.mutedValue) {
                NSLog("SidePane: muted audio output %@", uid)
                return .silenced
            }
            defaults.removeObject(forKey: AudioConstants.silencedOutputDefaultsKey)
        }
        let volumes = Self.settableVolumes(of: device)
        guard !volumes.isEmpty else {
            NSLog("SidePane: audio output %@ accepts neither mute nor volume", uid)
            return .unsupported
        }
        save(SilencedOutput(deviceUID: uid, previousMute: nil, previousVolumes: volumes))
        let silenced = volumes.allSatisfy { channel in
            Self.write(device, Self.outputAddress(kAudioDevicePropertyVolumeScalar, element: channel.element), AudioConstants.silencedVolume)
        }
        NSLog("SidePane: set volume to zero on audio output %@ ok=%d", uid, silenced ? 1 : 0)
        return silenced ? .silenced : .unsupported
    }

    private func restoreSaved() {
        guard let data = defaults.data(forKey: AudioConstants.silencedOutputDefaultsKey) else { return }
        defaults.removeObject(forKey: AudioConstants.silencedOutputDefaultsKey)
        guard let saved = try? JSONDecoder().decode(SilencedOutput.self, from: data) else { return }
        guard let device = AudioDevices.device(withUID: saved.deviceUID) else {
            NSLog("SidePane: audio output %@ is gone, nothing to restore", saved.deviceUID)
            return
        }
        if let previousMute = saved.previousMute {
            _ = Self.write(device, Self.outputAddress(kAudioDevicePropertyMute, element: kAudioObjectPropertyElementMain), previousMute)
        }
        for channel in saved.previousVolumes {
            _ = Self.write(device, Self.outputAddress(kAudioDevicePropertyVolumeScalar, element: channel.element), channel.volume)
        }
        NSLog("SidePane: restored audio output %@", saved.deviceUID)
    }

    private func save(_ output: SilencedOutput) {
        guard let data = try? JSONEncoder().encode(output) else { return }
        defaults.set(data, forKey: AudioConstants.silencedOutputDefaultsKey)
    }

    private func watchDefaultOutput() {
        guard defaultOutputListener == nil else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self, isActive else { return }
            NSLog("SidePane: default audio output changed")
            onDefaultOutputChange?(silenceDefaultOutput())
        }
        var address = AudioConstants.defaultOutputAddress
        guard AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener) == noErr else { return }
        defaultOutputListener = listener
    }

    private func stopWatchingDefaultOutput() {
        guard let listener = defaultOutputListener else { return }
        var address = AudioConstants.defaultOutputAddress
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener)
        defaultOutputListener = nil
    }


    private static func outputAddress(_ selector: AudioObjectPropertySelector, element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    }

    private static func settableVolumes(of device: AudioObjectID) -> [ChannelVolume] {
        let mainVolume = volume(of: device, element: kAudioObjectPropertyElementMain)
        if let mainVolume { return [mainVolume] }
        return AudioConstants.stereoChannelElements.compactMap { volume(of: device, element: $0) }
    }

    private static func volume(of device: AudioObjectID, element: AudioObjectPropertyElement) -> ChannelVolume? {
        let address = outputAddress(kAudioDevicePropertyVolumeScalar, element: element)
        guard isSettable(device, address), let volume = read(device, address, initial: Float32(0)) else { return nil }
        return ChannelVolume(element: element, volume: volume)
    }

    private static func isSettable(_ device: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        var settable: DarwinBoolean = false
        guard AudioObjectHasProperty(device, &address), AudioObjectIsPropertySettable(device, &address, &settable) == noErr else { return false }
        return settable.boolValue
    }

    private static func read<Value: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, initial: Value) -> Value? {
        var address = address
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        guard AudioObjectHasProperty(object, &address), AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func write<Value: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: Value) -> Bool {
        var address = address
        var value = value
        return AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &value) == noErr
    }
}
