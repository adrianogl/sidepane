enum HostConnectionPhase {
    case idle
    case connecting
    case awaitingPairResponse
    case confirmingCode
    case awaitingHelloAck
    case established
    case closed
}
