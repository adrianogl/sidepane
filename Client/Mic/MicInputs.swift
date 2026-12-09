import AVFoundation
import SidePaneKit

enum MicInputs {
    static func available(deviceName: String) -> [MicInput] {
        (AVAudioSession.sharedInstance().availableInputs ?? []).map { input(for: $0, deviceName: deviceName) }
    }

    static func current(deviceName: String) -> MicInput? {
        AVAudioSession.sharedInstance().currentRoute.inputs.first.map { input(for: $0, deviceName: deviceName) }
    }

    static var savedUID: String? {
        UserDefaults.standard.string(forKey: MicConstants.preferredInputKey)
    }

    static func save(uid: String) {
        UserDefaults.standard.set(uid, forKey: MicConstants.preferredInputKey)
    }

    static func applyPreferred(to session: AVAudioSession) {
        let ports = session.availableInputs ?? []
        guard let uid = MicInputChoice.preferredUID(
            saved: savedUID,
            available: ports.map(\.uid),
            builtIn: ports.first { $0.portType == .builtInMic }?.uid
        ), let port = ports.first(where: { $0.uid == uid }) else { return }
        guard session.currentRoute.inputs.first?.uid != port.uid || session.preferredInput?.uid != port.uid else { return }
        do {
            try session.setPreferredInput(port)
            EventLog.write("mic input \(port.portType.rawValue)")
        } catch {
            EventLog.write("mic input \(port.portType.rawValue) refused: \(error)")
        }
    }

    private static func input(for port: AVAudioSessionPortDescription, deviceName: String) -> MicInput {
        MicInput(
            id: port.uid,
            name: port.portType == .builtInMic ? deviceName : port.portName,
            isBluetooth: MicConstants.bluetoothInputTypes.contains(port.portType)
        )
    }
}
