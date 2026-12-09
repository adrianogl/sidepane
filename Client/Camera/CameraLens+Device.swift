import AVFoundation

extension CameraLens {
    static func available() -> [CameraLens] {
        let devices = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .builtInUltraWideCamera],
            mediaType: .video,
            position: .unspecified
        ).devices
        return allCases.filter { lens in devices.contains { lens.matches($0) } }
    }

    static func saved() -> CameraLens {
        UserDefaults.standard.string(forKey: CameraConstants.lensKey).flatMap(CameraLens.init(rawValue:)) ?? .front
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: CameraConstants.lensKey)
    }

    var device: AVCaptureDevice? {
        AVCaptureDevice.default(deviceType, for: .video, position: position)
    }

    var isMirrored: Bool { self == .front }

    private var deviceType: AVCaptureDevice.DeviceType {
        self == .ultraWide ? .builtInUltraWideCamera : .builtInWideAngleCamera
    }

    private var position: AVCaptureDevice.Position {
        self == .front ? .front : .back
    }

    private func matches(_ device: AVCaptureDevice) -> Bool {
        device.deviceType == deviceType && device.position == position
    }
}
