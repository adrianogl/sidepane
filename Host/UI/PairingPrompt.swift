enum PairingPrompt: Equatable {
    case waitingForDevice
    case confirming(code: String, deviceName: String)
    case waitingForDeviceConfirmation(code: String, deviceName: String)
}
