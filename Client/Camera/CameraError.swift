import Foundation

enum CameraError: Error {
    case noFrontCamera
    case configurationFailed
    case encoderUnavailable(OSStatus)
    case invalidPort
}
