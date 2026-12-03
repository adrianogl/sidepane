import CoreAudio

struct SilencedOutput: Codable, Equatable {
    let deviceUID: String
    let previousMute: UInt32?
    let previousVolumes: [ChannelVolume]
}
