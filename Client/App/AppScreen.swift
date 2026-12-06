enum AppScreen {
    case hosts
    case pairing(PairingPrompt)
    case stream(StreamStatus)
    case trackpad(hostName: String)
}
