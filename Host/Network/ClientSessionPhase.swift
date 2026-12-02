enum ClientSessionPhase {
    case awaitingFirstMessage
    case awaitingReveal(PairingHandshake)
    case awaitingPairConfirm(PairingDecision)
    case awaitingDisplay(SessionRequest)
    case awaitingFirstSealed(SessionHandshake)
    case streaming
    case finished
}
