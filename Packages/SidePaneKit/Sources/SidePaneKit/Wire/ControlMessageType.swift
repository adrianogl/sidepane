enum ControlMessageType: UInt8 {
    case pairRequest = 1
    case pairResponse = 2
    case pairReveal = 3
    case pairConfirm = 4
    case hello = 5
    case helloAck = 6
    case ping = 7
    case pong = 8
    case keyframeRequest = 9
    case input = 10
    case bye = 11
    case lossReport = 12
    case key = 13
    case nack = 14
    case hostDetails = 15
}
