enum AppScreen {
    case hosts
    case pairing(PairingPrompt)
    case stream(StreamStatus)
}
