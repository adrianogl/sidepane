import CoreAudio

struct ChannelVolume: Codable, Equatable {
    let element: AudioObjectPropertyElement
    let volume: Float32
}
