import AVFoundation

enum MicAccess {
    static func request(completion: @escaping @Sendable (Bool) -> Void) {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            completion(true)
        case .undetermined:
            AVAudioApplication.requestRecordPermission(completionHandler: completion)
        default:
            completion(false)
        }
    }
}
