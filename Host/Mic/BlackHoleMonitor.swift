import CoreAudio
import Foundation

final class BlackHoleMonitor {
    var onChange: ((Bool) -> Void)?
    private(set) var isInstalled: Bool
    private var listener: AudioObjectPropertyListenerBlock?

    init() {
        isInstalled = AudioDevices.device(withUID: MicConstants.blackHoleUID) != nil
        NSLog("SidePane: blackhole installed=%d", isInstalled ? 1 : 0)
    }

    deinit {
        stop()
    }

    func start() {
        guard listener == nil else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.refresh() }
        var address = Self.devicesAddress
        guard AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener) == noErr else {
            NSLog("SidePane: could not watch the audio device list")
            return
        }
        self.listener = listener
        refresh()
    }

    func stop() {
        guard let listener else { return }
        var address = Self.devicesAddress
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener)
        self.listener = nil
    }

    private func refresh() {
        let installed = AudioDevices.device(withUID: MicConstants.blackHoleUID) != nil
        guard installed != isInstalled else { return }
        isInstalled = installed
        NSLog("SidePane: blackhole installed=%d", installed ? 1 : 0)
        onChange?(installed)
    }

    private static var devicesAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }
}
