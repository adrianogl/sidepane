import AVFoundation

enum AudioOutputs {
    static func currentName(deviceName: String) -> String {
        guard let port = AVAudioSession.sharedInstance().currentRoute.outputs.first,
              !AudioConstants.builtInOutputTypes.contains(port.portType)
        else { return deviceName }
        return port.portName
    }
}
