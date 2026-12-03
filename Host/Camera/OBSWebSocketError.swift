import Foundation

enum OBSWebSocketError: Error {
    case invalidAddress
    case unexpectedMessage
    case notIdentified
    case requestFailed(String, Int)
    case virtualCameraInactive
    case collectionSwitched
    case configUnreadable
}
