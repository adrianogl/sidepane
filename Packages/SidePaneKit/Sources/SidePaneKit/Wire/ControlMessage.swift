import Foundation

public enum ControlMessage: Sendable, Equatable {
    case pairRequest(deviceID: UUID, deviceName: String, publicKey: Data, commitment: Data)
    case pairResponse(hostName: String, publicKey: Data, hostPairNonce: Data)
    case pairReveal(clientPairNonce: Data)
    case pairConfirm(accepted: Bool)
    case hello(protocolVersion: UInt16, deviceID: UUID, deviceName: String, clientNonce: Data, videoPort: UInt16, display: ClientDisplay)
    case helloAck(hostNonce: Data, hostFingerprint: String, displayWidth: UInt16, displayHeight: UInt16)
    case ping(clientTime: UInt64)
    case pong(clientTime: UInt64, hostTime: UInt64)
    case keyframeRequest
    case input(InputEvent)
    case bye(ByeReason)
    case lossReport(received: UInt32, lost: UInt32)
    case key(usage: UInt16, isDown: Bool)
    case nack(frameID: UInt32, fragments: [UInt16])
    case hostDetails(modelName: String, tailscaleName: String, artwork: Data)
    case cameraOn(videoPort: UInt16)
    case cameraOff
    case cameraStatus(CameraStatus)
    case cameraKeyframeRequest
    case audioRequest(enabled: Bool)
    case audioStatus(enabled: Bool, port: UInt16)
    case audioUnavailable
}
